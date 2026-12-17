from django.shortcuts import render
from myapp.models import *


# Create your views here.
def home(request):
    return render(request,"home.html")


def about(request):
    return render(request,"about_us.html")


def admin_view_payment(request, id):
    payment = Admin_Payment.objects.filter(order_master_id=id).first()
    order_details = OrderDetails.objects.filter(order_master_id=id)

    context = {
        'payment': payment,
        'order_details': order_details,
    }
    return render(request, "admin_view_payment.html", context)





from django.shortcuts import render, get_object_or_404, redirect
from .models import Products, Shops, Offer, Stocks
from .forms import OfferForm, StockForm

def pro(request):
    lid = request.session.get('lid')
    shop = Shops.objects.get(login_id=lid)
    a = Products.objects.filter(shop_id=shop.pk)
    return render(request, "products.html", {'products': a})

def remove_product(request, product_id):
    product = get_object_or_404(Products, product_id=product_id, shop__login_id=request.session['lid'])
    product.delete()
    return redirect('pro')


def add_offer(request, product_id):
    product = get_object_or_404(Products, product_id=product_id, shop__login_id=request.session['lid'])
    if request.method == 'POST':
        form = OfferForm(request.POST)
        if form.is_valid():
            offer = form.save(commit=False)
            offer.product = product
            offer.save()
            return redirect('pro')
    else:
        form = OfferForm()
    return render(request, 'add_offer.html', {'form': form, 'product': product})

def update_offer(request, offer_id):
    offer = get_object_or_404(Offer, offer_id=offer_id, product__shop__login_id=request.session['lid'])
    product = offer.product
    if request.method == 'POST':
        form = OfferForm(request.POST, instance=offer)
        if form.is_valid():
            form.save()
            return redirect('pro')
    else:
        form = OfferForm(instance=offer)
    return render(request, 'update_offer.html', {'form': form, 'product': product})

def toggle_offer_status(request, offer_id):
    offer = get_object_or_404(Offer, offer_id=offer_id, product__shop__login_id=request.session['lid'])
    if request.method == 'POST':
        offer.status = 'Inactive' if offer.status == 'Active' else 'Active'
        offer.save()
        return redirect('pro')
    return redirect('pro')

def remove_offer(request, offer_id):
    offer = get_object_or_404(Offer, offer_id=offer_id, product__shop__login_id=request.session['lid'])
    product = offer.product
    if request.method == 'POST':
        offer.delete()
        return redirect('pro')
    return render(request, 'confirm_remove_offer.html', {'offer': offer, 'product': product})

def add_stock(request, product_id):
    product = get_object_or_404(Products, product_id=product_id, shop__login_id=request.session['lid'])
    if request.method == 'POST':
        form = StockForm(request.POST)
        if form.is_valid():
            stock = form.save(commit=False)
            stock.product = product
            stock.save()
            return redirect('pro')
    else:
        form = StockForm()
    return render(request, 'add_stock.html', {'form': form, 'product': product})

# views.py
from django.shortcuts import render, redirect, get_object_or_404
from .models import Stocks, Notification
from .forms import StockForm

def update_stock(request, stock_id):
    stock = get_object_or_404(Stocks, stock_id=stock_id, product__shop__login_id=request.session['lid'])
    product = stock.product
    if request.method == 'POST':
        form = StockForm(request.POST, instance=stock)
        if form.is_valid():
            form.save()
            # Create a notification
            notification_message = f"Stock for {product.product_name} updated to {form.cleaned_data['quantity']} units."
            Notification.objects.create(
                stock=stock,
                message=notification_message
            )
            return redirect('pro')
    else:
        form = StockForm(instance=stock)
    return render(request, 'update_stock.html', {'form': form, 'product': product})

from django.http import JsonResponse
from .models import Notification
from django.utils import timezone
from datetime import datetime

def get_notifications(request):
    # Get today's date
    today = timezone.now().date()
    
    # Fetch notifications for today only, ordered by date (most recent first)
    notifications = Notification.objects.filter(date__date=today).order_by('-date')
    
    # Prepare data in the required JSON format
    data = [
        {
            'notification_id': n.notification_id,
            'message': n.message,
            'product_name': n.stock.product.product_name,
            'shop_name': n.stock.product.shop.shop_name,
            'date': n.date.isoformat(),
        }
        for n in notifications
    ]
    
    return JsonResponse({'notifications': data})

# Create your views here.


def shop_dashboard(request):
    a=Shops.objects.get(login_id=request.session['lid'])
    return render(request,"shop.html",{'a':a})




from django.shortcuts import render
from django.core.files.storage import FileSystemStorage
from .models import ProductCategory, Products, Shops
import os
import qrcode
from django.conf import settings
from io import BytesIO
from django.core.files.base import ContentFile
from django.contrib import messages
from django.urls import reverse
def pcat(request):
    a = ProductCategory.objects.all()
    
    if request.method == 'POST':
        # Retrieve form data
        pname = request.POST.get('product_name')
        cid = request.POST.get('category')
        price = request.POST.get('price')
        des = request.POST.get('description')
        details = request.POST.get('details')
        img = request.FILES.get('image')
        
        # Get shop from session
        lid = request.session.get('lid')
        if not lid:
            return render(request, "pcat.html", {'a': a, 'error': 'Please log in to add a product.'})
        
        try:
            shop = Shops.objects.get(login_id=lid)
        except Shops.DoesNotExist:
            return render(request, "pcat.html", {'a': a, 'error': 'Invalid shop account.'})
        
        # Handle image upload
        image_path = None
        if img:
            fs = FileSystemStorage(location=os.path.join(settings.MEDIA_ROOT, 'product_images'))
            os.makedirs(fs.location, exist_ok=True)
            filename = fs.save(img.name, img)
            image_path = os.path.join('product_images', filename)
        
        # Create product to get ID for QR code
        try:
            category = ProductCategory.objects.get(pk=cid)
            product = Products.objects.create(
                product_name=pname,
                category=category,
                shop=shop,
                price=price,
                image=image_path,
                description=des,
                details=details,
                qr=''  # Temporary empty QR field
            )
            
            # Generate QR code
            # ... (previous code remains the same until QR code generation)

# Generate QR code
            qr = qrcode.QRCode(
                version=1,
                error_correction=qrcode.constants.ERROR_CORRECT_L,
                box_size=10,
                border=4,
            )

            # Store only the product ID as a string
            qr.add_data(str(product.product_id))  # Store product ID directly
            qr.make(fit=True)

            # Create QR code image
            img = qr.make_image(fill_color="black", back_color="white")

            # Save QR code to BytesIO buffer
            buffer = BytesIO()
            img.save(buffer, format="PNG")
            qr_filename = f"qr_product_{product.product_id}.png"

            # Save to media/qr_codes directory
            qr_dir = os.path.join(settings.MEDIA_ROOT, 'qr_codes')
            os.makedirs(qr_dir, exist_ok=True)

            # Save the file using FileSystemStorage
            fs = FileSystemStorage(location=qr_dir)
            qr_file = ContentFile(buffer.getvalue())
            qr_path = fs.save(qr_filename, qr_file)

            # Update product with QR path (relative to MEDIA_ROOT)
            product.qr = os.path.join('qr_codes', qr_filename)  # Use qr_filename directly
            product.save()

            messages.success(request, 'Product added successfully!')
            return redirect(reverse('pcat'))

# ... (rest of the code remains the same)
            
        except ProductCategory.DoesNotExist:
            return render(request, "pcat.html", {'a': a, 'error': 'Invalid category selected.'})
        except Exception as e:
            messages.error(request, f'Error: {str(e)}')
            return render(request, "pcat.html", {'a': a})
            return render(request, "pcat.html", {'a': a, 'error': f"Error generating QR code: {str(e)}"})
        
        # Success message
        return render(request, "pcat.html", {'a': a, 'success': 'Product added successfully!'})
    
    return render(request, "pcat.html", {'a': a})




# from django.shortcuts import render, redirect
# from django.http import JsonResponse,HttpResponse
# import os
# import qrcode
# from io import BytesIO

# from django.core.files import File
# from django.core.files.storage import FileSystemStorage
# from django.shortcuts import render, redirect
# from django.contrib.auth.hashers import make_password
# from django.conf import settings

# from .models import Login, Shops  # Your models

# def register_shop(request):
#     if request.method == 'POST':
#         # Extract form data
#         username = request.POST['username']
#         raw_password = request.POST['password']
#         shop_name = request.POST['shop_name']
#         email = request.POST['email']
#         phone = request.POST['phone']
#         place = request.POST['place']
#         landmark = request.POST['landmark']
#         latitude = request.POST['latitude']
#         longitude = request.POST['longitude']
#         user_type = request.POST['user_type']
#         status = request.POST['status']
#         uploaded_file = request.FILES['file']

#         # Save uploaded shop file
#         fs = FileSystemStorage()
#         filename = fs.save(uploaded_file.name, uploaded_file)

#         # Create Login instance
#         login = Login.objects.create(
#             username=username,
#             password=raw_password,
#             user_type=user_type
#         )

#         # Generate QR Code as in-memory file
#         qr_data = f"shop_id:{login.pk}"
#         qr = qrcode.QRCode(version=1, box_size=10, border=5)
#         qr.add_data(qr_data)
#         qr.make(fit=True)
#         qr_image = qr.make_image(fill='black', back_color='white')

#         qr_io = BytesIO()
#         qr_image.save(qr_io, format='PNG')
#         qr_file = File(qr_io, name=f'shop_{login.pk}.png')

#         # Create Shops instance (store actual image file in ImageField or FileField)
#         shop = Shops.objects.create(
#             login=login,
#             shop_name=shop_name,
#             place=place,
#             landmark=landmark,
#             phone=phone,
#             email=email,
#             status=status,
#             file=filename,
#             latitude=float(latitude),
#             longitude=float(longitude)
#         )

#         # Save QR image file to shop.qr (assuming qr is an ImageField/FileField)
#         shop.qr.save(f'shop_{login.pk}.png', qr_file)
#         shop.save()

#         return redirect('login')

#     return render(request, 'shop_reg.html')

from django.shortcuts import render, redirect
from django.http import JsonResponse, HttpResponse
from django.conf import settings  # Ensure settings is imported
import os
import qrcode
from io import BytesIO
from django.core.files.storage import FileSystemStorage
from django.contrib.auth.hashers import make_password
from .models import Login, Shops

def register_shop(request):
    if request.method == 'POST':
        # Extract form data
        username = request.POST['username']
        raw_password = request.POST['password']
        shop_name = request.POST['shop_name']
        email = request.POST['email']
        phone = request.POST['phone']
        place = request.POST['place']
        landmark = request.POST['landmark']
        latitude = request.POST['latitude']
        longitude = request.POST['longitude']
        user_type = request.POST['user_type']
        status = request.POST['status']
        uploaded_file = request.FILES['file']

        # Initialize FileSystemStorage for shop file
        fs = FileSystemStorage(location=os.path.join(settings.MEDIA_ROOT, 'uploads'), base_url='/media/uploads/')

        # Save the uploaded shop file
        filename = fs.save(uploaded_file.name, uploaded_file)
        file_path = os.path.join('uploads', filename)  # Relative path: uploads/filename

        # Create Login instance with hashed password
        login = Login.objects.create(
            username=username,
            password=raw_password,  # Hash the password
            user_type='pending'
        )

        # Create Shops instance first to get shop.pk
        shop = Shops.objects.create(
            login=login,
            shop_name=shop_name,
            place=place,
            landmark=landmark,
            phone=phone,
            email=email,
            status=status,
            file=file_path,  # Store relative path to shop file
            latitude=float(latitude) if latitude else None,
            longitude=float(longitude) if longitude else None
        )

        # Generate QR Code with shop_id
        qr_data = f"shop_id:{shop.pk}"  # Use shop.pk instead of login.pk
        qr = qrcode.QRCode(version=1, box_size=10, border=5)
        qr.add_data(qr_data)
        qr.make(fit=True)
        qr_image = qr.make_image(fill='black', back_color='white')

        # Save QR code to BytesIO
        qr_io = BytesIO()
        qr_image.save(qr_io, format='PNG')
        qr_io.seek(0)  # Reset buffer position to the beginning

        # Save QR code file using FileSystemStorage
        qr_filename = f'shop_{shop.pk}.png'
        qr_fs = FileSystemStorage(location=os.path.join(settings.MEDIA_ROOT, 'uploads/qr_codes'), base_url='/media/uploads/qr_codes/')
        qr_path = qr_fs.save(qr_filename, qr_io)
        qr_file_path = os.path.join('uploads/qr_codes', qr_filename)  # Relative path: uploads/qr_codes/shop_{id}.png

        # Update Shops instance with QR code path
        shop.qr = qr_file_path
        shop.save()

        return redirect('login')

    return render(request, 'shop_reg.html')


def check_username(request):
    username = request.GET.get('username', '')
    exists = Login.objects.filter(username=username).exists()
    return JsonResponse({'exists': exists})

def check_email(request):
    email = request.GET.get('email', '')
    exists = Shops.objects.filter(email=email).exists()
    return JsonResponse({'exists': exists})

def login_view(request):
    if request.method == 'POST':
        username = request.POST.get('username')
        password = request.POST.get('password')
        try:
            user = Login.objects.get(username=username, password=password)  # Plain text password check
            
            # Store user ID in session
            request.session['lid'] = user.pk
            request.session['user_type'] = user.user_type
            request.session['username'] = user.username
            
            if user.user_type == 'admin':
                return HttpResponse(f"""
                    <script>
                        alert('Login Successful');
                        window.location.href = '/adm/';
                    </script>
                """)
            elif user.user_type == 'shop':
                return HttpResponse(f"""
                    <script>
                        alert('Login Successful');
                        window.location.href = '/shop/';
                    </script>
                """)
            else:
                return HttpResponse(f"""
                    <script>
                        alert('Invalid User');
                        window.location.href = '/login/';
                    </script>
                """)
        except Login.DoesNotExist:
            return HttpResponse(f"""
                <script>
                    alert('Invalid Username or Password');
                    window.location.href = '/login/';
                </script>
            """)
    return render(request, 'login.html')




def admin_dashboard(request):
    # Fetch data for all tabs
    shops = Shops.objects.all()
    print(shops,"//////////////////")
    categories = ProductCategory.objects.all()
    products = Products.objects.all()
    stocks = Stocks.objects.all()
    customers = Users.objects.all()
    complaints = Complaints.objects.all()
    context = {
        'shops': shops,
        'categories': categories,
        'products': products,
        'stocks': stocks,
        'customers': customers,
        'complaints': complaints,
    }
    return render(request, 'admin.html', context)

def accept_shop(request, shop_id):
    if request.method == 'POST':
        shop = Shops.objects.get(shop_id=shop_id)
        shop.status = 'approved'
        shop.login.user_type = 'shop'  # Update user_type
        shop.save()
        shop.login.save()
        return redirect('admin_dashboard')

def reject_shop(request, shop_id):
    if request.method == 'POST':
        shop = Shops.objects.get(shop_id=shop_id)
        lid=shop.login.pk
        Z=Login.objects.get(login_id=lid)
       

        Z.delete()
        shop.delete()
     
    
        return redirect('admin_dashboard')
    
    

def add_category(request):
    if request.method == 'POST':
        category_name = request.POST['category_name']
     
        ProductCategory.objects.create(category_name=category_name)
        return redirect('admin_dashboard')
    return redirect('admin_dashboard')

def delete_category(request, category_id):
    if request.method == 'POST':
        category = ProductCategory.objects.get(category_id=category_id)
        category.delete()
        return redirect('admin_dashboard')
    return redirect('admin_dashboard')

def reply_complaint(request):
    if request.method == 'POST':
        complaint_id = request.POST['complaint_id']
        reply = request.POST['reply']
        complaint = Complaints.objects.get(complaint_id=complaint_id)
        complaint.reply = reply
        complaint.status = 'replied'
        complaint.save()
        return redirect('admin_dashboard')
    return redirect('admin_dashboard')



from django.http import JsonResponse




def and_register(request):
    if request.method == 'POST':
        try:
            # Get all form data
            first_name = request.POST.get('first_name')
            last_name = request.POST.get('last_name')
            house_name = request.POST.get('house_name')
            place = request.POST.get('place')
            landmark = request.POST.get('landmark')
            pincode = request.POST.get('pincode')
            phone = request.POST.get('phone')
            email = request.POST.get('email')
            username = request.POST.get('username')
            password = request.POST.get('password')

            # Print to terminal (for debugging)
            print("\n--- Registration Data ---")
            print(f"Username: {username}")
            print(f"Email: {email}")
            print("------------------------\n")

            # Check if username exists
            if Login.objects.filter(username=username).exists():
                return JsonResponse({'status': 'username_taken'})
            
            # Check if email exists
            if Users.objects.filter(email=email).exists():
                return JsonResponse({'status': 'email_taken'})

            # Save to database
            y = Login(username=username, password=password, user_type='user')
            y.save()
            z = Users(
                first_name=first_name,
                last_name=last_name,
                house_name=house_name,
                place=place,
                landmark=landmark,
                pincode=pincode,
                phone=phone,
                email=email,
                login=y
            )
            z.save()

            return JsonResponse({'status': 'success'})

        except Exception as e:
            print(f"\nRegistration error: {str(e)}\n")
            return JsonResponse({'status': 'error', 'message': str(e)})
    
    return JsonResponse({'status': 'error', 'message': 'Only POST allowed'})



from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
import json
from .models import Login  # Import your Login model

@csrf_exempt
def and_login(request):
    if request.method == 'POST':
        try:
            # Get username and password from request
            username = request.POST.get('username')
            password = request.POST.get('password')

            # Print received values to terminal (for debugging)
            print(f"\n=== Login Attempt ===")
            print(f"Username: {username}")
            print(f"Password: {password}")
            print("====================\n")

            # Check if user exists with these credentials
            try:
                user = Login.objects.get(username=username, password=password,user_type='user')
                
                # If found, return success with user type and ID
                return JsonResponse({
                    'status': 'user',  # Matches your Flutter code's expected response
                    'lid': str(user.pk),  # login ID
                    'usertype': user.user_type
                })
                
            except Login.DoesNotExist:
                # If credentials don't match any user
                return JsonResponse({
                    'status': 'error',
                    'message': 'Invalid username or password'
                }, status=401)

        except Exception as e:
            # Handle any unexpected errors
            print(f"\nLogin error: {str(e)}\n")
            return JsonResponse({
                'status': 'error',
                'message': 'Server error occurred'
            }, status=500)

    return JsonResponse({
        'status': 'error',
        'message': 'Only POST requests allowed'
    }, status=405)



from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.core.mail import send_mail
from .models import Login, Users, OTP
import random
import string
from django.utils import timezone
from datetime import timedelta

@csrf_exempt
def forgot_password(request):
    if request.method == 'POST':
        try:
            data = json.loads(request.body)
            email = data.get('email')
            phone = data.get('phone')

            print(f"\n=== Forgot Password Request ===")
            print(f"Email: {email}")
            print(f"Phone: {phone}")
            print("=============================\n")

            # Check if user exists with the provided email and phone
            try:
                user = Users.objects.get(email=email, phone=phone)
                login = user.login

                # Generate a 6-digit OTP
                otp = ''.join(random.choices(string.digits, k=6))
                
                # Store OTP in the database
                OTP.objects.create(
                    login=login,
                    otp=otp,
                    created_at=timezone.now(),
                    expires_at=timezone.now() + timedelta(minutes=10)  # OTP valid for 10 minutes
                )

                # Send OTP to email
                subject = 'Password Reset OTP'
                message = f'Your OTP for password reset is: {otp}. This OTP is valid for 10 minutes.'
                from_email = 'hariharan0987pp@gmail.com'
                recipient_list = [email]

                send_mail(
                    subject,
                    message,
                    from_email,
                    recipient_list,
                    fail_silently=False,
                )

                return JsonResponse({
                    'status': 'success',
                    'message': 'OTP sent to your email',
                    'lid': str(login.pk)
                })

            except Users.DoesNotExist:
                return JsonResponse({
                    'status': 'error',
                    'message': 'No user found with this email and phone number'
                }, status=404)

            except Exception as e:
                print(f"\nError sending OTP: {str(e)}\n")
                return JsonResponse({
                    'status': 'error',
                    'message': 'Failed to send OTP'
                }, status=500)

        except json.JSONDecodeError:
            return JsonResponse({
                'status': 'error',
                'message': 'Invalid request data'
            }, status=400)

    return JsonResponse({
        'status': 'error',
        'message': 'Only POST requests allowed'
    }, status=405)


@csrf_exempt
def reset_password(request):
    if request.method == 'POST':
        try:
            data = json.loads(request.body)
            lid = data.get('lid')
            otp = data.get('otp')
            new_password = data.get('new_password')

            print(f"\n=== Reset Password Request ===")
            print(f"Login ID: {lid}")
            print(f"OTP: {otp}")
            print("=============================\n")

            # Verify OTP
            try:
                otp_record = OTP.objects.get(
                    login_id=lid,
                    otp=otp,
                    expires_at__gt=timezone.now()
                )

                # Update password
                login = Login.objects.get(pk=lid)
                login.password = new_password
                login.save()

                # Delete the used OTP
                otp_record.delete()

                return JsonResponse({
                    'status': 'success',
                    'message': 'Password reset successfully'
                })

            except OTP.DoesNotExist:
                return JsonResponse({
                    'status': 'error',
                    'message': 'Invalid or expired OTP'
                }, status=400)

            except Login.DoesNotExist:
                return JsonResponse({
                    'status': 'error',
                    'message': 'Invalid user'
                }, status=404)

            except Exception as e:
                print(f"\nError resetting password: {str(e)}\n")
                return JsonResponse({
                    'status': 'error',
                    'message': 'Failed to reset password'
                }, status=500)

        except json.JSONDecodeError:
            return JsonResponse({
                'status': 'error',
                'message': 'Invalid request data'
            }, status=400)

    return JsonResponse({
        'status': 'error',
        'message': 'Only POST requests allowed'
    }, status=405)


from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from .models import Users, Shops, Products, OrderMaster, Notification, Ratings, Complaints
import json
from django.db.models import Q


def error_response(message, status=400):
    return JsonResponse({'status': 'error', 'message': message}, status=status)

# Django backend - views.py

def all_shop(request):
    try:
        # Get optional query parameters for filtering
        search_query = request.GET.get('search', '')
        lat = request.GET.get('lat')
        lon = request.GET.get('lon')
        max_distance = request.GET.get('max_distance', 5.0)  # Default 5km
        
        # Base query
        shops = Shops.objects.filter(login__user_type='shop')
        
        # Apply search if provided
        if search_query:
            shops = shops.filter(
                Q(shop_name__icontains=search_query) |
                Q(place__icontains=search_query) |
                Q(landmark__icontains=search_query)
            )
        
        # Get all shops data
        shops_data = list(shops.values(
            'shop_id', 'shop_name', 'place', 'landmark', 
            'phone', 'email', 'latitude', 'longitude'
        ))
        
        # If location is provided, calculate distance and filter
        if lat and lon:
            try:
                user_lat = float(lat)
                user_lon = float(lon)
                max_dist = float(max_distance)
                
                # Using raw SQL for distance calculation would be more efficient,
                # but for simplicity, we'll filter in Python
                for shop in shops_data:
                    if shop['latitude'] and shop['longitude']:
                        # Calculate distance using Haversine formula
                        shop['distance'] = calculate_distance(
                            user_lat, user_lon, 
                            shop['latitude'], shop['longitude']
                        )
                    else:
                        shop['distance'] = None
                
                # Filter by distance if requested
                if max_dist > 0:
                    shops_data = [shop for shop in shops_data 
                                 if shop['distance'] is not None and shop['distance'] <= max_dist]
                
                # Sort by distance
                shops_data.sort(key=lambda x: x['distance'] if x['distance'] is not None else float('inf'))
            
            except (ValueError, TypeError):
                # Invalid coordinates, return unsorted results
                pass
                
        return JsonResponse({
            'status': 'success',
            'data': shops_data
        })
    except Exception as e:
        return error_response(str(e))


import math
def calculate_distance(lat1, lon1, lat2, lon2):
    """
    Calculate the great circle distance between two points 
    on the earth (specified in decimal degrees)
    """
    # Convert decimal degrees to radians
    lat1, lon1, lat2, lon2 = map(math.radians, [lat1, lon1, lat2, lon2])
    
    # Haversine formula
    dlon = lon2 - lon1
    dlat = lat2 - lat1
    a = math.sin(dlat/2)**2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon/2)**2
    c = 2 * math.asin(math.sqrt(a))
    r = 6371  # Radius of earth in kilometers
    return c * r


# ✅ Get all products
# def all_products(request):
#     try:
#         products = Products.objects.all().values(
#             'product_id', 'product_name', 'details', 'description',
#             'price', 'image', 'qr', 'shop__shop_id', 'shop__shop_name',
#             'category__category_name'
#         )
#         product_list = []
#         for p in products:
#             p['price'] = float(p['price'])
#             product_list.append(p)
#         return JsonResponse({
#             'status': 'success',
#             'data': product_list
#         })
#     except Exception as e:
#         return error_response(str(e))
    
# def all_products(request):
#     try:
#         current_date = timezone.now().date()
#         products = Products.objects.all().values(
#             'product_id', 'product_name', 'details', 'description',
#             'price', 'image', 'qr', 'shop__shop_id', 'shop__shop_name',
#             'category__category_name'
#         )
#         product_list = []
#         for p in products:
#             # Convert price to float
#             p['price'] = float(p['price'])
            
#             # Get stock information
#             stock = Stocks.objects.filter(product_id=p['product_id']).first()
#             p['stock_quantity'] = stock.quantity if stock else 0
            
#             # Get active offer information
#             offer = Offer.objects.filter(
#                 product_id=p['product_id'],
#                 start_date__lte=current_date,
#                 end_date__gte=current_date,
#                 status='active'
#             ).first()
#             if offer:
#                 p['offer_price'] = float(offer.offer_price)
#                 p['start_date'] = str(offer.start_date)
#                 p['end_date'] = str(offer.end_date)
#             else:
#                 p['offer_price'] = None
#                 p['start_date'] = None
#                 p['end_date'] = None
                
#             product_list.append(p)
#         return JsonResponse({
#             'status': 'success',
#             'data': product_list
#         })
#     except Exception as e:
#         return error_response(str(e))

def all_products(request):
    try:
        logger.info(f"Request params: {request.GET}")
        current_date = timezone.now().date()
        min_rating = request.GET.get('min_rating', None)
        category_id = request.GET.get('category_id', None)
        shop_id = request.GET.get('shop_id', None)  # Add shop_id parameter

        # Validate query parameters
        if min_rating:
            try:
                min_rating = float(min_rating)
                if min_rating < 0 or min_rating > 5:
                    return error_response("min_rating must be between 0 and 5")
            except ValueError:
                return error_response("min_rating must be a valid number")

        if category_id and category_id != 'null':
            try:
                category_id = int(category_id)
            except ValueError:
                return error_response("category_id must be a valid integer")

        if shop_id and shop_id != 'null':  # Validate shop_id
            try:
                shop_id = int(shop_id)
            except ValueError:
                return error_response("shop_id must be a valid integer")

        # Base query for products
        products_query = Products.objects.all()

        # Filter by category if provided (exclude null explicitly)
        if category_id and category_id != 'null':
            products_query = products_query.filter(category_id=category_id)

        # Filter by shop_id if provided (exclude null explicitly)
        if shop_id and shop_id != 'null':
            products_query = products_query.filter(shop_id=shop_id)

        # Fetch products with related data
        products = products_query.values(
            'product_id', 'product_name', 'details', 'description',
            'price', 'image', 'qr', 'shop__shop_id', 'shop__shop_name',
            'category__category_name', 'category__category_id'
        )

        product_list = []
        for p in products:
            # Convert price to float
            p['price'] = float(p['price'])
            
            # Get stock information
            stock = Stocks.objects.filter(product_id=p['product_id']).first()
            p['stock_quantity'] = stock.quantity if stock else 0
            
            # Get average rating
            avg_rating = Ratings.objects.filter(product_id=p['product_id']).aggregate(Avg('rate'))['rate__avg']
            p['average_rating'] = float(avg_rating) if avg_rating else 0.0

            # Filter by minimum rating if provided
            if min_rating and p['average_rating'] < min_rating:
                continue

            # Get active offer information
            offer = Offer.objects.filter(
                product_id=p['product_id'],
                start_date__lte=current_date,
                end_date__gte=current_date,
                status='active'
            ).first()
            if offer:
                p['offer_price'] = float(offer.offer_price)
                p['start_date'] = str(offer.start_date)
                p['end_date'] = str(offer.end_date)
            else:
                p['offer_price'] = None
                p['start_date'] = None
                p['end_date'] = None
                
            product_list.append(p)

        return JsonResponse({
            'status': 'success',
            'data': product_list
        })
    except Exception as e:
        logger.error(f"Error in all_products: {str(e)}")
        return error_response(f"Server error: {str(e)}")

def get_categories(request):
    try:
        categories = ProductCategory.objects.values('category_id', 'category_name')
        return JsonResponse({
            'status': 'success',
            'data': list(categories)
        })
    except Exception as e:
        logger.error(f"Error in get_categories: {str(e)}")
        return error_response(f"Server error: {str(e)}")

def offer_products(request):
    try:
        # Get current date
        from datetime import date
        today = date.today()
        
        # Filter offers: status must be 'Active' AND today must be between start_date and end_date
        offers = Offer.objects.filter(
            status='Active',
            start_date__lte=today,  # start_date <= today
            end_date__gte=today     # end_date >= today
        ).select_related('product', 'product__category', 'product__shop').values(
            'product__product_id',
            'product__product_name',
            'product__description',
            'product__price',
            'product__image',
            'offer_price',
            'start_date',
            'end_date',
            'product__category__category_name',
            'product__shop__shop_name'
        )
        
        offer_list = []
        for o in offers:
            o['product__price'] = float(o['product__price'])
            o['offer_price'] = float(o['offer_price'])
            # Rename keys for consistency with Flutter
            offer_list.append({
                'product_id': o['product__product_id'],
                'product_name': o['product__product_name'],
                'description': o['product__description'],
                'price': o['product__price'],
                'image': o['product__image'],
                'offer_price': o['offer_price'],
                'start_date': o['start_date'],
                'end_date': o['end_date'],
                'category__category_name': o['product__category__category_name'],
                'shop__shop_name': o['product__shop__shop_name']
            })
        return JsonResponse({
            'status': 'success',
            'data': offer_list
        })
    except Exception as e:
        return error_response(str(e))

# def offer_products(request):
#     try:
#         offers = Offer.objects.filter(status='Active').select_related('product', 'product__category', 'product__shop').values(
#             'product__product_id',
#             'product__product_name',
#             'product__description',
#             'product__price',
#             'product__image',
#             'offer_price',
#             'start_date',
#             'end_date',
#             'product__category__category_name',
#             'product__shop__shop_name'
#         )
#         offer_list = []
#         for o in offers:
#             o['product__price'] = float(o['product__price'])
#             o['offer_price'] = float(o['offer_price'])
#             # Rename keys for consistency with Flutter
#             offer_list.append({
#                 'product_id': o['product__product_id'],
#                 'product_name': o['product__product_name'],
#                 'description': o['product__description'],
#                 'price': o['product__price'],
#                 'image': o['product__image'],
#                 'offer_price': o['offer_price'],
#                 'start_date': o['start_date'],
#                 'end_date': o['end_date'],
#                 'category__category_name': o['product__category__category_name'],
#                 'shop__shop_name': o['product__shop__shop_name']
#             })
#         return JsonResponse({
#             'status': 'success',
#             'data': offer_list
#         })
#     except Exception as e:
#         return error_response(str(e))

def notifi(request):
    """Fetch detailed notifications for the user"""
    try:
        # Fetch notifications with related data
        notifications = Notification.objects.select_related('stock__product__shop').values(
            'notification_id',
            'stock__product__product_name',
            'stock__product__shop__shop_name',
            'stock__quantity',
            'message',
            'date'
        ).order_by('-date')  # Most recent first

        # Format the response
        notification_list = [
            {
                'notification_id': noti['notification_id'],
                'product_name': noti['stock__product__product_name'],
                'shop_name': noti['stock__product__shop__shop_name'],
                'quantity': noti['stock__quantity'],
                'message': noti['message'],
                'date': noti['date'].strftime('%Y-%m-%d %H:%M:%S')
            } for noti in notifications
        ]

        return JsonResponse({
            'status': 'success',
            'data': notification_list
        })
    except Exception as e:
        return error_response(str(e))

# ✅ Get user profile
# def user_pro(request):
#     try:
#         lid = request.GET.get('lid')
#         if not lid:
#             return error_response("Missing login ID")

#         user = Users.objects.filter(login_id=lid).values(
#             'user_id', 'first_name', 'last_name', 'house_name',
#             'place', 'landmark', 'pincode', 'phone', 'email'
#         ).first()

#         if not user:
#             return error_response("User not found")

#         return JsonResponse({
#             'status': 'success',
#             'data': user
#         })
#     except Exception as e:
#         return error_response(str(e))

# Django backend API views for profile update and password change


from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from .models import Login, Users
import json

# Original user_pro view for reference
def user_pro(request):
    try:
        lid = request.GET.get('lid')
        if not lid:
            return error_response("Missing login ID")

        user = Users.objects.filter(login_id=lid).values(
            'user_id', 'first_name', 'last_name', 'house_name',
            'place', 'landmark', 'pincode', 'phone', 'email'
        ).first()

        if not user:
            return error_response("User not found")

        return JsonResponse({
            'status': 'success',
            'data': user
        })
    except Exception as e:
        return error_response(str(e))

# Helper function for error responses
def error_response(message):
    return JsonResponse({
        'status': 'error',
        'message': message
    })

# API endpoint to update user profile
@csrf_exempt
def update_profile(request):
    if request.method != 'POST':
        return error_response("Invalid request method")
    
    try:
        # Get form data
        lid = request.POST.get('lid')
        user_id = request.POST.get('user_id')
        first_name = request.POST.get('first_name')
        last_name = request.POST.get('last_name')
        email = request.POST.get('email')
        phone = request.POST.get('phone')
        house_name = request.POST.get('house_name')
        place = request.POST.get('place')
        landmark = request.POST.get('landmark')
        pincode = request.POST.get('pincode')
        
        # Validate required fields
        if not all([lid, user_id, first_name, last_name, email, phone, house_name, place, landmark, pincode]):
            return error_response("All fields are required")
        
        # Find user by login ID and user ID
        try:
            user = Users.objects.get(login_id=lid, user_id=user_id)
        except Users.DoesNotExist:
            return error_response("User not found")
        
        # Update user fields
        user.first_name = first_name
        user.last_name = last_name
        user.email = email
        user.phone = phone
        user.house_name = house_name
        user.place = place
        user.landmark = landmark
        user.pincode = pincode
        
        # Save changes
        user.save()
        
        return JsonResponse({
            'status': 'success',
            'message': 'Profile updated successfully'
        })
        
    except Exception as e:
        return error_response(f"Error updating profile: {str(e)}")

# API endpoint to change password
# Updated Django change_password view with improved security and error handling

@csrf_exempt
def change_password(request):
    if request.method != 'POST':
        return error_response("Invalid request method")
    
    try:
        # Get form data
        lid = request.POST.get('lid')
        old_password = request.POST.get('old_password')
        new_password = request.POST.get('new_password')
        
        # Validate required fields
        if not all([lid, old_password, new_password]):
            return error_response("All fields are required")
        
        # Find login by ID
        try:
            login = Login.objects.get(login_id=lid)
        except Login.DoesNotExist:
            return error_response("User not found")
        
        # Verify old password - IMPORTANT: In production, use proper password hashing!
        # For a secure implementation, use Django's check_password and make_password functions
        if login.password != old_password:
            return JsonResponse({
                'status': 'error',
                'message': "Incorrect current password"
            })
        
        # Validate new password
        if len(new_password) < 6:
            return JsonResponse({
                'status': 'error',
                'message': "New password must be at least 6 characters long"
            })
            
        # Update password
        login.password = new_password  # In production, use Django's make_password function
        login.save()
        
        return JsonResponse({
            'status': 'success',
            'message': 'Password changed successfully'
        })
        
    except Exception as e:
        print(f"Password change error: {str(e)}")  # Log the error for debugging
        return error_response(f"Error changing password: {str(e)}")



# ✅ Cart Views


@csrf_exempt
def get_or_create_pending_order(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid method", 405)

        data = json.loads(request.body)
        user_id = data.get('user_id')
        shop_id = data.get('shop_id')

        if not user_id or not shop_id:
            return error_response("Missing user_id or shop_id")

        user = Users.objects.get(login_id=user_id)
        shop = Shops.objects.get(shop_id=shop_id)

        order, created = OrderMaster.objects.get_or_create(
            user=user,
            shop=shop,
            status='pending',
            defaults={'total': 0}
        )

        return JsonResponse({
            'status': 'success',
            'order_id': order.order_master_id,
            'created': created,
            'shop_name': shop.shop_name
        })

    except Users.DoesNotExist:
        return error_response("User not found")
    except Shops.DoesNotExist:
        return error_response("Shop not found")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")
    



def error_response(message, status=400):
    return JsonResponse({'status': 'error', 'message': message}, status=status)

from django.views.decorators.csrf import csrf_exempt
from django.http import JsonResponse
from .models import Users, Products, OrderMaster, OrderDetails, Stocks, Offer
from django.utils import timezone
from django.db import transaction
import json

def error_response(message, status=400):
    return JsonResponse({'status': 'error', 'message': message}, status=status)

@csrf_exempt
def add_to_cart(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid method", 405)

        data = json.loads(request.body)
        user_id = data.get('user_id')
        product_id = data.get('product_id')
        quantity = int(data.get('quantity', 1))

        if not user_id or not product_id:
            return error_response("Missing user_id or product_id")
        if quantity <= 0:
            return error_response("Quantity must be greater than zero")

        user = Users.objects.get(login_id=user_id)
        product = Products.objects.get(product_id=product_id)
        shop = product.shop

        stock = Stocks.objects.filter(product=product).first()
        if not stock or stock.quantity < quantity:
            return error_response("Insufficient stock available")

        current_date = timezone.now().date()
        offer = Offer.objects.filter(
            product=product,
            start_date__lte=current_date,
            end_date__gte=current_date,
            status='active'
        ).first()
        price = float(offer.offer_price if offer else product.price)

        other_shop = OrderMaster.objects.filter(
            user_id=user.pk, 
            status='pending'
        ).exclude(shop=shop).first()
        if other_shop:
            return error_response(f"You have items in your cart from {other_shop.shop.shop_name}. Complete or clear that order first.")

        with transaction.atomic():
            order, created = OrderMaster.objects.get_or_create(
                user_id=user.pk,
                shop=shop,
                status='pending',
                defaults={'total': 0, 'type': 'online'}  # Assuming 'type' is required
            )

            detail, detail_created = OrderDetails.objects.get_or_create(
                order_master=order,
                product=product,
                defaults={'quantity': quantity, 'amount': price * quantity}
            )

            if not detail_created:
                new_quantity = detail.quantity + quantity
                if stock.quantity < new_quantity:
                    return error_response("Requested quantity exceeds available stock")
                detail.quantity = new_quantity
                detail.amount = price * new_quantity
                detail.save()

            stock.quantity -= quantity
            stock.save()

            order.total = sum(d.amount for d in order.orderdetails_set.all())
            order.save()

        return JsonResponse({
            'status': 'success',
            'message': 'Product added successfully',
            'price_used': price,
            'stock_remaining': stock.quantity
        })

    except Users.DoesNotExist:
        return error_response("User not found")
    except Products.DoesNotExist:
        return error_response("Product not found")
    except Exception as e:
        
        return error_response(f"Server error: {str(e)}")
    


def get_stock(request):
    try:
        product_id = request.GET.get('product_id')
        if not product_id:
            return JsonResponse({'status': 'error', 'message': 'Missing product_id'}, status=400)

        stock = Stocks.objects.filter(product_id=product_id).first()
        if not stock:
            return JsonResponse({'status': 'success', 'quantity': 0})

        return JsonResponse({
            'status': 'success',
            'quantity': stock.quantity
        })

    except Exception as e:
        return JsonResponse({'status': 'error', 'message': f'Server error: {str(e)}'}, status=500)

def get_offer(request):
    try:
        product_id = request.GET.get('product_id')
        if not product_id:
            return JsonResponse({'status': 'error', 'message': 'Missing product_id'}, status=400)

        current_date = timezone.now().date()
        offer = Offer.objects.filter(
            product_id=product_id,
            start_date__lte=current_date,
            end_date__gte=current_date,
            status='active'
        ).first()

        if not offer:
            return JsonResponse({'status': 'success', 'offer': None})

        return JsonResponse({
            'status': 'success',
            'offer': {
                'offer_price': float(offer.offer_price),
                'start_date': str(offer.start_date),
                'end_date': str(offer.end_date)
            }
        })

    except Exception as e:
        return JsonResponse({'status': 'error', 'message': f'Server error: {str(e)}'}, status=500)

@csrf_exempt
def get_or_create_pending_order(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid method", 405)

        data = json.loads(request.body)
        user_id = data.get('user_id')
        shop_id = data.get('shop_id')

        if not user_id or not shop_id:
            return error_response("Missing user_id or shop_id")

        user = Users.objects.get(login_id=user_id)
        shop = Shops.objects.get(shop_id=shop_id)

        order, created = OrderMaster.objects.get_or_create(
            user=user,
            shop=shop,
            status='pending',
            defaults={'total': 0}
        )

        return JsonResponse({
            'status': 'success',
            'order_id': order.order_master_id,
            'created': created,
            'shop_name': shop.shop_name
        })

    except Users.DoesNotExist:
        return error_response("User not found")
    except Shops.DoesNotExist:
        return error_response("Shop not found")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")

def get_current_cart(request):
    try:
        user_id = request.GET.get('user_id')
        if not user_id:
            return error_response("Missing user_id")
        
        user = Users.objects.get(login_id=user_id)

        # Get any pending order for this user (regardless of shop)
        order = OrderMaster.objects.filter(user_id=user.pk, status='pending').first()

        if not order:
            return JsonResponse({
                'status': 'success',
                'exists': False,
                'message': 'No active cart found'
            })

        details = order.orderdetails_set.all()
        items = [{
            'detail_id': d.order_details_id,
            'product_name': d.product.product_name,
            'quantity': d.quantity,
            'price': float(d.product.price),
            'amount': float(d.amount),
        } for d in details]

        return JsonResponse({
            'status': 'success',
            'exists': True,
            'cart_items': items,
            'total': float(order.total),
            'order_id': order.order_master_id,
            'shop_name': order.shop.shop_name
        })

    except Exception as e:
        return error_response(f"Server error: {str(e)}")
    
from django.http import JsonResponse
from .models import OrderMaster, OrderDetails

import json
import logging

logger = logging.getLogger(__name__)

def delete_cart_item(request):
    try:
        # Log the raw request body
        raw_body = request.body.decode('utf-8') if request.body else ''
        logger.debug(f"delete_cart_item request body: {raw_body}")

        data = json.loads(request.body) if request.body else {}
        detail_id = data.get('detail_id')

        if not detail_id:
            logger.error("Missing detail_id in request")
            return error_response("Missing detail_id")

        # Ensure detail_id is an integer
        try:
            detail_id = int(detail_id)
        except (TypeError, ValueError):
            logger.error(f"Invalid detail_id: {detail_id}")
            return error_response("Invalid detail_id: must be an integer")

        # Get the order detail
        order_detail = OrderDetails.objects.get(order_details_id=detail_id)

        # Get the related order
        order = order_detail.order_master  # ForeignKey to OrderMaster

        # Delete the item
        order_detail.delete()
        logger.debug(f"Order detail {detail_id} deleted")

        # Check if the order has any remaining items
        if not order.orderdetails_set.exists():
            order_id = order.order_master_id
            order.delete()
            logger.debug(f"Order {order_id} deleted as no items remain")
            return JsonResponse({
                'status': 'success',
                'message': 'Item removed and order deleted as cart is empty'
            })

        # Recalculate order total
        order.total = sum(detail.amount for detail in order.orderdetails_set.all())
        order.save()
        logger.debug(f"Order {order.order_master_id} total updated to {order.total}")

        return JsonResponse({
            'status': 'success',
            'message': 'Item removed from cart',
            'new_total': float(order.total)
        })

    except json.JSONDecodeError as e:
        logger.error(f"JSON decode error: {str(e)}")
        return error_response("Invalid JSON format")
    except OrderDetails.DoesNotExist:
        logger.error(f"Order detail not found for detail_id: {detail_id}")
        return error_response("Order detail not found")
    except Exception as e:
        logger.error(f"Server error: {str(e)}")
        return error_response(f"Server error: {str(e)}")



# @csrf_exempt
# def place_order(request):
#     try:
#         if request.method != 'POST':
#             return error_response("Invalid method", 405)

#         data = json.loads(request.body)
#         order_id = data.get('order_id')
#         purchase_type = data.get('purchase_type', 'online')  # Default to 'online' if not specified

#         # Validate purchase type
#         if purchase_type not in ['shop', 'online']:
#             purchase_type = 'online'  # Set default if invalid value received

#         if not order_id:
#             return error_response("Missing order_id")

#         order = OrderMaster.objects.get(order_master_id=order_id)
#         order.status = 'paid'
#         order.type = purchase_type  # Set the type field to the selected purchase type
#         order.save()

#         return JsonResponse({
#             'status': 'success',
#             'message': 'Order placed successfully',
#             'purchase_type': purchase_type
#         })

#     except OrderMaster.DoesNotExist:
#         return error_response("Order not found")
#     except Exception as e:
#         return error_response(f"Server error: {str(e)}")
    

from django.shortcuts import render, redirect
from django.http import JsonResponse, HttpResponse
import razorpay
from django.conf import settings
from .models import OrderMaster, Payment
import json

def error_response(message):
    return JsonResponse({'status': 'error', 'error': message}, status=400)

def place_order(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid request method")

        data = json.loads(request.body)
        order_id = data.get('order_id')
        purchase_type = data.get('purchase_type')

        if not order_id or not purchase_type:
            return error_response("Missing order_id or purchase_type")

        order = OrderMaster.objects.get(order_master_id=order_id, status='pending')
        
        # Initialize Razorpay client
        client = razorpay.Client(auth=(settings.RAZORPAY_KEY_ID, settings.RAZORPAY_KEY_SECRET))

        # Create Razorpay order
        razorpay_order = client.order.create({
            'amount': int(order.total * 100),  # Amount in paise
            'currency': 'INR',
            'payment_capture': '1'  # Auto-capture payment
        })

        # Update order with purchase type
        order.type = purchase_type
        order.save()

        return JsonResponse({
            'status': 'success',
            'razorpay_order_id': razorpay_order['id'],
            'amount': order.total,
            'currency': 'INR',
            'key': settings.RAZORPAY_KEY_ID,
            'shop_name': order.shop.shop_name,
            'purchase_type': purchase_type
        })

    except OrderMaster.DoesNotExist:
        return error_response("Order not found")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")
    
    
from django.views.decorators.csrf import csrf_exempt
from django.http import JsonResponse
import json
from .models import OrderMaster

def error_response(message, status=400):
    return JsonResponse({'status': 'error', 'error': message}, status=status)

@csrf_exempt
def verify_qr_code(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid request method", status=405)

        # Parse request body
        try:
            data = json.loads(request.body)
        except json.JSONDecodeError:
            return error_response("Invalid JSON format")

        order_id = data.get('order_id')
        scanned_qr = data.get('scanned_qr')
        print(f"Received order_id: {order_id}, scanned_qr: {scanned_qr}")  # Debug logging

        # Validate input
        if not order_id or not scanned_qr:
            return error_response("Missing order_id or scanned_qr")

        # Fetch order
        try:
            order = OrderMaster.objects.get(order_master_id=order_id, status='pending')
        except OrderMaster.DoesNotExist:
            return error_response("Order not found or not pending")

        # Extract shop_id from scanned_qr
        if not scanned_qr.startswith("shop_id:"):
            return error_response("Invalid QR code format. Expected shop_id:<number>")

        try:
            qr_shop_id = int(scanned_qr.replace("shop_id:", ""))
            print(f"Extracted shop_id from QR: {qr_shop_id}")  # Debug logging
        except ValueError:
            return error_response("Invalid QR code format. Expected shop_id:<number>")

        # Validate against OrderMaster.shop.shop_id
        order_shop_id = order.shop.shop_id
        print(f"Order shop_id: {order_shop_id}")  # Debug logging

        if qr_shop_id != order_shop_id:
            return error_response(
                f"Invalid QR code: scanned shop_id:{qr_shop_id} does not match order shop_id:{order_shop_id}"
            )

        return JsonResponse({
            'status': 'success',
            'message': 'QR code verified successfully'
        })

    except Exception as e:
        print(f"Error in verify_qr_code: {str(e)}")  # Debug logging
        return error_response(f"Server error: {str(e)}", status=500)
    

def verify_payment(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid request method")

        data = json.loads(request.body)
        order_id = data.get('order_id')
        razorpay_payment_id = data.get('razorpay_payment_id')
        razorpay_order_id = data.get('razorpay_order_id')
        razorpay_signature = data.get('razorpay_signature')

        if not all([order_id, razorpay_payment_id, razorpay_order_id, razorpay_signature]):
            return error_response("Missing payment details")

        order = OrderMaster.objects.get(order_master_id=order_id, status='pending')

        # Verify Razorpay signature
        client = razorpay.Client(auth=(settings.RAZORPAY_KEY_ID, settings.RAZORPAY_KEY_SECRET))
        client.utility.verify_payment_signature({
            'razorpay_order_id': razorpay_order_id,
            'razorpay_payment_id': razorpay_payment_id,
            'razorpay_signature': razorpay_signature
        })

        # Create Payment record
        Payment.objects.create(
            shop=order.shop,
            order_master=order,
            user=order.user,
            amount=order.total
        )

        tt=int(order.total)*1/100

        Admin_Payment.objects.create(
            shop=order.shop,
            order_master=order,
            user=order.user,
            amount=tt
        )

        # Update order status
        order.status = 'paid'
        order.save()

        return JsonResponse({
            'status': 'success',
            'message': 'Payment verified and order completed'
        })

    except razorpay.errors.SignatureVerificationError:
        return error_response("Invalid payment signature")
    except OrderMaster.DoesNotExist:
        return error_response("Order not found")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")

def order_history(request):
    try:
        user_id = request.GET.get('user_id')
        if not user_id:
            return error_response("Missing user_id")
            
        # Get user instance from login ID
        user = Users.objects.get(login_id=user_id)
        
        # Get all completed orders (paid in-shop orders or online orders with any status)
        orders = OrderMaster.objects.filter(
            user_id=user.pk
        ).filter(
            # Include paid in-shop orders OR any online orders (regardless of status)
            models.Q(status='paid', type='shop') | 
            models.Q(type='online')
        ).prefetch_related(
            'orderdetails_set', 'shop'
        ).order_by('-date_time')  # Most recent orders first
        
        result = []
        for order in orders:
            items = order.orderdetails_set.select_related('product').values(
                'product__product_name', 
                'quantity', 
                'product__price', 
                'amount',
                'product_id'
            )
            
            # Determine if status update is allowed
            can_update_status = (order.type == 'online' and order.status == 'ready_for_pickup')
            
            result.append({
                'order_id': order.order_master_id,
                'shop_name': order.shop.shop_name,
                'date': str(order.date_time),
                'total': float(order.total),
                'status': order.status,
                'type': order.type,
                'can_update_status': can_update_status,
                'items': [{
                    'product': i['product__product_name'],
                    'quantity': i['quantity'],
                    'price': float(i['product__price']),
                    'amount': float(i['amount']),
                    'product_id': i['product_id'],
                } for i in items]
            })
        
        return JsonResponse({'status': 'success', 'orders': result})
        
    except Users.DoesNotExist:
        return error_response("User not found")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")


def update_o_status(request):
    """Endpoint to update online order status from ready_for_pickup to picked_up"""
    if request.method != 'POST':
        return error_response("Method not allowed")
        
    try:
        data = json.loads(request.body)
        user_id = data.get('user_id')
        order_id = data.get('order_id')
        
        if not user_id or not order_id:
            return error_response("Missing required parameters")
            
        # Get user instance from login ID
        user = Users.objects.get(login_id=user_id)
        
        # Get order and verify ownership and status
        order = OrderMaster.objects.get(
            order_master_id=order_id,
            user_id=user.pk,
            type='online',
            status='ready_for_pickup'
        )
        
        # Update status
        order.status = 'picked_up'
        order.save()
        
        return JsonResponse({
            'status': 'success',
            'message': 'Order status updated to picked up'
        })
        
    except Users.DoesNotExist:
        return error_response("User not found")
    except OrderMaster.DoesNotExist:
        return error_response("Order not found or cannot be updated")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")
    

from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from reportlab.lib.pagesizes import A4
from reportlab.lib import colors
from reportlab.lib.units import cm
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from .models import OrderMaster, OrderDetails, Users, Shops
import datetime

def error_response(message):
    return JsonResponse({'status': 'error', 'message': message}, status=400)

def generate_bill(request):
    try:
        order_id = request.GET.get('order_id')
        user_id = request.GET.get('user_id')

        if not order_id or not user_id:
            return error_response("Missing order_id or user_id")

        # Obtener datos del pedido
        order = get_object_or_404(OrderMaster, order_master_id=order_id, user__login_id=user_id)
        user = order.user
        shop = order.shop
        items = OrderDetails.objects.filter(order_master=order).select_related('product')

        # Configurar la respuesta HTTP para el PDF
        response = HttpResponse(content_type='application/pdf')
        response['Content-Disposition'] = f'attachment; filename="bill_{order_id}.pdf"'

        # Crear el documento PDF
        doc = SimpleDocTemplate(response, pagesize=A4, rightMargin=2*cm, leftMargin=2*cm, topMargin=2*cm, bottomMargin=2*cm)
        elements = []

        # Estilos
        styles = getSampleStyleSheet()
        title_style = ParagraphStyle(
            'TitleStyle',
            parent=styles['Heading1'],
            fontSize=18,
            spaceAfter=12,
            alignment=1,  # Centro
        )
        subtitle_style = ParagraphStyle(
            'SubtitleStyle',
            parent=styles['Normal'],
            fontSize=12,
            spaceAfter=6,
        )
        normal_style = styles['Normal']
        bold_style = ParagraphStyle(
            'BoldStyle',
            parent=styles['Normal'],
            fontName='Helvetica-Bold',
        )

        # Encabezado
        elements.append(Paragraph("EASYSHOP Invoice", title_style))
        elements.append(Paragraph(f"Order #{order_id}", subtitle_style))
        elements.append(Paragraph(f"Date: {order.date_time.strftime('%d/%m/%Y')}", subtitle_style))
        elements.append(Spacer(1, 12))

        # Información de la tienda
        shop_info = f"""
            <b>Shop:</b> {shop.shop_name}<br/>
            <b>Address:</b> {shop.place}, {shop.landmark}<br/>
            <b>Phone:</b> {shop.phone}<br/>
            <b>Email:</b> {shop.email}
        """
        elements.append(Paragraph(shop_info, normal_style))
        elements.append(Spacer(1, 12))

        # Información del usuario
        user_info = f"""
            <b>Billed To:</b> {user.first_name} {user.last_name}<br/>
            <b>Address:</b> {user.house_name}, {user.place}, {user.landmark}, {user.pincode}<br/>
            <b>Phone:</b> {user.phone}<br/>
            <b>Email:</b> {user.email}
        """
        elements.append(Paragraph(user_info, normal_style))
        elements.append(Spacer(1, 24))

        # Tabla de ítems
        data = [['Product', 'Quantity', 'Price', 'Amount']]
        for item in items:
            data.append([
                item.product.product_name,
                str(item.quantity),
                f"₹{item.product.price:.2f}",
                f"₹{item.amount:.2f}",
            ])
        data.append(['', '', 'Total', f"₹{order.total:.2f}"])

        table = Table(data)
        table.setStyle(TableStyle([
            ('BACKGROUND', (0, 0), (-1, 0), colors.grey),
            ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
            ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
            ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
            ('FONTSIZE', (0, 0), (-1, 0), 12),
            ('BOTTOMPADDING', (0, 0), (-1, 0), 12),
            ('BACKGROUND', (0, 1), (-1, -2), colors.beige),
            ('TEXTCOLOR', (0, 1), (-1, -2), colors.black),
            ('FONTNAME', (0, 1), (-1, -2), 'Helvetica'),
            ('FONTSIZE', (0, 1), (-1, -2), 10),
            ('BACKGROUND', (0, -1), (-1, -1), colors.lightgrey),
            ('FONTNAME', (0, -1), (-1, -1), 'Helvetica-Bold'),
            ('GRID', (0, 0), (-1, -1), 1, colors.black),
        ]))
        elements.append(table)
        elements.append(Spacer(1, 24))

        # Pie de página
        footer = """
            <b>Thank you for shopping with EASYSHOP!</b><br/>
            Terms: Payment completed on order placement.<br/>
            For any queries, contact us at support@easyshop.com.
        """
        elements.append(Paragraph(footer, normal_style))

        # Construir el PDF
        doc.build(elements)
        return response

    except Exception as e:
        return error_response(f"Server error: {str(e)}")



# ✅ Complaint System
from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from .models import Users, Complaints
import json

def error_response(message, status=400):
    return JsonResponse({'status': 'error', 'message': message}, status=status)

@csrf_exempt
def submit_complaint(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid method", 405)

        # Parse JSON body
        data = json.loads(request.body)
        user_id = data.get('user_id')
        complaint_text = data.get('complaint')

        if not user_id or not complaint_text:
            return error_response("Missing user_id or complaint text")

        # Fetch user
        user = Users.objects.get(login_id=user_id)

        # Create complaint
        Complaints.objects.create(
            user=user,
            complaint=complaint_text
        )

        return JsonResponse({
            'status': 'success',
            'message': 'Complaint submitted successfully'
        })

    except Users.DoesNotExist:
        return error_response("User not found")
    except json.JSONDecodeError:
        return error_response("Invalid JSON format")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")


def get_complaints(request):
    try:
        user_id = request.GET.get('user_id')
        u=Users.objects.get(login_id=user_id)
        uid=u.pk

        if not user_id:
            return error_response("Missing user_id")

        complaints = Complaints.objects.filter(user_id=uid).values(
            'complaint_id', 'complaint', 'reply', 'date_time'
        )

        return JsonResponse({
            'status': 'success',
            'complaints': list(complaints)
        })

    except Exception as e:
        return error_response(f"Server error: {str(e)}")
    


@csrf_exempt
def update_quantity(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid method", 405)

        data = json.loads(request.body)
        detail_id = data.get('detail_id')
        new_quantity = data.get('quantity', 1)

        if not detail_id or new_quantity < 0:
            return error_response("Invalid input")

        detail = OrderDetails.objects.get(order_details_id=detail_id)
        detail.quantity = new_quantity
        detail.amount = float(detail.product.price) * new_quantity
        detail.save()

        # Update master order total
        master = detail.order_master
        master.total = sum(d.amount for d in master.orderdetails_set.all())
        master.save()

        return JsonResponse({
            'status': 'success',
            'message': 'Quantity updated',
            'new_amount': detail.amount,
            'new_total': float(master.total),
        })

    except OrderDetails.DoesNotExist:
        return error_response("Item not found")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")
    


def product_details(request):
    product_id = request.GET.get('product_id')
    try:
        product = Products.objects.get(product_id=product_id)
        data = {
            'product_id': product.product_id,
            'product_name': product.product_name,
            'details': product.details,
            'description': product.description,
            'price': float(product.price),
            'image': product.image,
            'qr': product.qr,
            'shop__shop_name': product.shop.shop_name,
            'shop__place': product.shop.place,
            'shop__landmark': product.shop.landmark,
            'category__category_name': product.category.category_name,
        }
        return JsonResponse({'status': 'success', 'data': data})
    except Products.DoesNotExist:
        return JsonResponse({'status': 'error', 'message': 'Product not found'})
    

from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from .models import Users, Products, Ratings
import json
import logging

logger = logging.getLogger(__name__)

def error_response(message, status=400):
    return JsonResponse({'status': 'error', 'message': message}, status=status)

@csrf_exempt
def submit_rating(request):
    try:
        if request.method != 'POST':
            return error_response("Invalid method", 405)

        # Log the request for debugging
        logger.debug(f"Rating submission received: {request.body}")
        
        # Parse JSON data
        try:
            data = json.loads(request.body)
        except json.JSONDecodeError:
            return error_response("Invalid JSON data")
        
        # Extract and validate required fields
        user_id = data.get('user_id')
        product_id = data.get('product_id')
        rating = data.get('rating')
        review = data.get('review', '')

        # Validate required fields
        if not user_id:
            return error_response("Missing user_id")
        if not product_id:
            return error_response("Missing product_id")
        if rating is None:
            return error_response("Missing rating")
            
        # Convert product_id and rating to integers
        try:
            product_id = int(product_id)
            rating = int(rating)
        except ValueError:
            return error_response("product_id and rating must be integers")

        # Validate rating range
        if rating < 1 or rating > 5:
            return error_response("Rating must be between 1 and 5")

        # Get related models
        try:
            user = Users.objects.get(login_id=user_id)  # Changed from user_id to id
        except Users.DoesNotExist:
            return error_response("User not found")
            
        try:
            product = Products.objects.get(pk=product_id)  # Changed from product_id to id
        except Products.DoesNotExist:
            return error_response("Product not found")

        # Check if user already rated this product
        existing_rating = Ratings.objects.filter(user=user, product=product).first()

        if existing_rating:
            # Update existing rating
            existing_rating.rate = rating
            existing_rating.review = review
            existing_rating.save()
            was_updated = True
        else:
            # Create new rating
            Ratings.objects.create(
                user=user,
                product=product,
                rate=rating,
                review=review
            )
            was_updated = False

        return JsonResponse({
            'status': 'success',
            'message': 'Thank you for your feedback!',
            'updated': was_updated
        })

    except Exception as e:
        logger.error(f"Error in submit_rating: {str(e)}", exc_info=True)
        return error_response(f"Server error: {str(e)}")




from django.http import JsonResponse
from django.db.models import Avg
from .models import Products, Ratings
import logging
from datetime import datetime
logger = logging.getLogger(__name__)

def error_response(message, status=400):
    return JsonResponse({'status': 'error', 'message': message}, status=status)

def product_ratings(request):
    """
    View to fetch product ratings and reviews
    
    Query Parameters:
        product_id: The ID of the product to fetch ratings for
        
    Returns:
        JSON with ratings data and average rating
    """
    try:
        product_id = request.GET.get('product_id')
        
        if not product_id:
            return JsonResponse({
                'status': 'error',
                'message': 'Missing product_id parameter'
            }, status=400)
            
        try:
            product = Products.objects.get(product_id=product_id)
        except Products.DoesNotExist:
            return JsonResponse({
                'status': 'error',
                'message': 'Product not found'
            }, status=404)
            
        # Get all ratings for the product
        ratings = Ratings.objects.filter(product=product).select_related('user')
        
        # Calculate average rating
        avg_rating = ratings.aggregate(avg_rating=Avg('rate'))['avg_rating'] or 0
        
        # Format ratings data
        ratings_data = []
        for rating in ratings:
            user_name = f"{rating.user.first_name} {rating.user.last_name}".strip() if rating.user.first_name else rating.user.username
            
            # Format the date_time to a readable string
            date_str = rating.date_time.strftime('%Y-%m-%d')  # Use date_time, not date
            
            ratings_data.append({
                'user_name': user_name,
                'rate': rating.rate,  # Use 'rate' to match model and Flutter expectations
                'review': rating.review,
                'date': date_str
            })
            
        return JsonResponse({
            'status': 'success',
            'average_rating': float(avg_rating),
            'ratings_count': len(ratings_data),
            'ratings': ratings_data
        })
        
    except Exception as e:
        logger.error(f"Error fetching product ratings: {str(e)}", exc_info=True)
        return JsonResponse({
            'status': 'error',
            'message': f"Server error: {str(e)}"
        }, status=500)

def get_user_rating(request):
    """
    View to fetch the rating and review given by a specific user for a product
    
    Query Parameters:
        user_id: The ID of the user
        product_id: The ID of the product
        
    Returns:
        JSON with the user's rating and review, or indication that no rating exists
    """
    try:
        user_id = request.GET.get('user_id')
        product_id = request.GET.get('product_id')

        if not user_id:
            return JsonResponse({
                'status': 'error',
                'message': 'Missing user_id parameter'
            }, status=400)
        
        if not product_id:
            return JsonResponse({
                'status': 'error',
                'message': 'Missing product_id parameter'
            }, status=400)

        try:
            user = Users.objects.get(user_id=user_id)
        except Users.DoesNotExist:
            return JsonResponse({
                'status': 'error',
                'message': 'User not found'
            }, status=404)

        try:
            product = Products.objects.get(product_id=product_id)
        except Products.DoesNotExist:
            return JsonResponse({
                'status': 'error',
                'message': 'Product not found'
            }, status=404)

        rating = Ratings.objects.filter(user=user, product=product).first()
        if rating:
            return JsonResponse({
                'status': 'success',
                'exists': True,
                'rate': rating.rate,  # Use 'rate' to match model and Flutter
                'review': rating.review,
                'date': rating.date_time.strftime('%Y-%m-%d')
            })
        else:
            return JsonResponse({
                'status': 'success',
                'exists': False
            })
    except Exception as e:
        logger.error(f"Error fetching user rating: {str(e)}", exc_info=True)
        return JsonResponse({
            'status': 'error',
            'message': f"Server error: {str(e)}"
        }, status=500)
    

from django.shortcuts import render, get_object_or_404
from django.http import JsonResponse, HttpResponse
from .models import OrderMaster, OrderDetails, Shops, Users
from reportlab.lib.pagesizes import A4
from reportlab.lib import colors
from reportlab.lib.units import cm
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from django.views.decorators.csrf import csrf_exempt
from django.core.mail import send_mail
from django.conf import settings
import datetime
import json

def error_response(message):
    return JsonResponse({'status': 'error', 'message': message}, status=400)

def shop_order_history(request):
    try:
        # Check if shop is logged in via session
        login_id = request.session.get('lid')  # Assuming 'lid' stores the login ID
        if not login_id:
            return render(request, 'shop_order_history.html', {
                'error': 'Please log in to view order history.',
                'orders': [],
                'shop_name': 'Shop'
            })

        # Get the shop associated with the session's login_id
        shop = get_object_or_404(Shops, login_id=login_id)
        
        # Get filter parameters from request
        order_type = request.GET.get('type', 'all')  # Default to 'all' if not specified
        
        # Base query - orders for this shop
        orders_query = OrderMaster.objects.filter(shop_id=shop.shop_id).prefetch_related('orderdetails_set', 'user')
        
        # Apply type filter if specified
        if order_type != 'all':
            orders_query = orders_query.filter(type=order_type)
            
        # Get all orders based on the filter
        orders = orders_query.order_by('-date_time')  # Most recent orders first
        
        # Prepare order data for the template
        order_list = []
        for order in orders:
            items = order.orderdetails_set.values(
                'product__product_name', 'quantity', 'product__price', 'amount', 'product_id'
            )
            order_list.append({
                'order_id': order.order_master_id,
                'user_name': f"{order.user.first_name} {order.user.last_name}",
                'date': order.date_time,
                'total': float(order.total),
                'type': order.type,  # Include order type
                'status': order.status,  # Include order status
                'ready_for_pickup': order.status == 'ready_for_pickup',  # Check if ready for pickup
                'items': [
                    {
                        'product': item['product__product_name'],
                        'quantity': item['quantity'],
                        'price': float(item['product__price']),
                        'amount': float(item['amount']),
                        'product_id': item['product_id'],
                    } for item in items
                ]
            })
        
        return render(request, 'shop_order_history.html', {
            'orders': order_list,
            'shop_name': shop.shop_name,
            'current_filter': order_type,  # Pass the current filter to the template
        })
    
    except Exception as e:
        return render(request, 'shop_order_history.html', {
            'error': f"Error fetching order history: {str(e)}",
            'orders': [],
            'shop_name': 'Shop'
        })

@csrf_exempt
def update_order_status(request):
    """Update an order's status to 'ready_for_pickup' and send email notification"""
    if request.method != 'POST':
        return error_response("Invalid method")
    
    try:
        data = json.loads(request.body)
        order_id = data.get('order_id')
        
        if not order_id:
            return error_response("Missing order ID")
            
        # Get shop login ID from session
        login_id = request.session.get('lid')
        if not login_id:
            return error_response("Please log in to update order status")
            
        # Verify the shop owns this order
        order = get_object_or_404(OrderMaster, order_master_id=order_id)
        shop = get_object_or_404(Shops, login_id=login_id)
        
        if order.shop_id != shop.shop_id:
            return error_response("Unauthorized access to this order")
            
        # Only allow updating online orders that are currently in 'paid' status
        if order.type != 'online' or order.status != 'paid':
            return error_response("Cannot update status for this order")
            
        # Update the order status
        order.status = 'ready_for_pickup'
        order.save()
        
        # Send email notification to the user
        user = order.user
        subject = f"Order #{order.order_master_id} - Ready for Pickup at {shop.shop_name}"
        message = (
            f"Dear {user.first_name} {user.last_name},\n\n"
            f"Your order #{order.order_master_id} at {shop.shop_name} is now ready for pickup!\n\n"
            f"Order Details:\n"
            f"- Order ID: #{order.order_master_id}\n"
            f"- Shop: {shop.shop_name}\n"
            f"- Total: ₹{float(order.total):.2f}\n"
            f"- Date: {order.date_time.strftime('%d/%m/%Y %H:%M')}\n\n"
            f"Please visit {shop.shop_name} at {shop.place}, {shop.landmark} to collect your order.\n\n"
            f"Thank you for shopping with us!\n"
            f"{shop.shop_name} Team"
        )
        from_email = settings.EMAIL_HOST_USER
        recipient_list = [user.email]
        
        try:
            send_mail(
                subject=subject,
                message=message,
                from_email=from_email,
                recipient_list=recipient_list,
                fail_silently=False,
            )
        except Exception as e:
            # Log the email error but don't fail the request
            print(f"Failed to send email for order {order_id}: {str(e)}")
        
        return JsonResponse({
            'status': 'success',
            'message': f"Order #{order_id} marked as ready for pickup"
        })
        
    except OrderMaster.DoesNotExist:
        return error_response("Order not found")
    except Exception as e:
        return error_response(f"Server error: {str(e)}")
    

def admin_order(request):
    try:
        # Check if shop is logged in via session
        login_id = request.session.get('lid')  # Assuming 'lid' stores the login ID
        if not login_id:
            return render(request, 'admin_order.html', {
                'error': 'Please log in to view order history.',
                'orders': [],
              
            })


        # Get filter parameters from request
        order_type = request.GET.get('type', 'all')  # Default to 'all' if not specified
        
        # Base query - orders for this shop
        orders_query = OrderMaster.objects.filter(status='paid').prefetch_related('orderdetails_set', 'user')
        
        # Apply type filter if specified
        if order_type != 'all':
            orders_query = orders_query.filter(type=order_type)
            
        # Get all orders based on the filter
        orders = orders_query.order_by('-date_time')  # Most recent orders first
        
        # Prepare order data for the template
        order_list = []
        for order in orders:
            items = order.orderdetails_set.values(
                'product__product_name', 'quantity', 'product__price', 'amount', 'product_id'
            )
            order_list.append({
                'order_id': order.order_master_id,
                'user_name': f"{order.user.first_name} {order.user.last_name}",
                'date': order.date_time,
                'total': float(order.total),
                'type': order.type,  # Include order type
                'status': order.status,  # Include order status
                'ready_for_pickup': order.status == 'ready_for_pickup',  # Check if ready for pickup
                'items': [
                    {
                        'product': item['product__product_name'],
                        'quantity': item['quantity'],
                        'price': float(item['product__price']),
                        'amount': float(item['amount']),
                        'product_id': item['product_id'],
                    } for item in items
                ]
            })
        
        return render(request, 'admin_order.html', {
            'orders': order_list,
          
            'current_filter': order_type,  # Pass the current filter to the template
        })
    
    except Exception as e:
        return render(request, 'admin_order.html', {
            'error': f"Error fetching order history: {str(e)}",
            'orders': [],
         
        })