from django.db import models

class Login(models.Model):
    login_id = models.AutoField(primary_key=True)
    username = models.CharField(max_length=100, unique=True)
    password = models.CharField(max_length=100)
    user_type = models.CharField(max_length=50)

    class Meta:
        db_table = 'login'

class Shops(models.Model):
    shop_id = models.AutoField(primary_key=True)
    login = models.ForeignKey(Login, on_delete=models.CASCADE)
    shop_name = models.CharField(max_length=100)
    place = models.CharField(max_length=100)
    landmark = models.CharField(max_length=100)
    phone = models.CharField(max_length=15)
    file = models.CharField(max_length=1500)

    email = models.EmailField()
    status = models.CharField(max_length=20)
    qr = models.CharField(max_length=200, null=True, blank=True)
    latitude = models.FloatField(null=True, blank=True)
    longitude = models.FloatField(null=True, blank=True)

    class Meta:
        db_table = 'shops'

class ProductCategory(models.Model):
    category_id = models.AutoField(primary_key=True)
    category_name = models.CharField(max_length=100)

    class Meta:
        db_table = 'product_category'

class Products(models.Model):
    product_id = models.AutoField(primary_key=True)
    category = models.ForeignKey(ProductCategory, on_delete=models.CASCADE)
    shop = models.ForeignKey(Shops, on_delete=models.CASCADE)
    product_name = models.CharField(max_length=100)
    details = models.TextField()
    description = models.TextField()
    price = models.DecimalField(max_digits=10, decimal_places=2)
    image = models.CharField(max_length=200, null=True, blank=True)
    qr = models.CharField(max_length=200, null=True, blank=True)

    class Meta:
        db_table = 'products'

class Stocks(models.Model):
    stock_id = models.AutoField(primary_key=True)
    product = models.ForeignKey(Products, on_delete=models.CASCADE)
    quantity = models.IntegerField()
    date_time = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'stocks'

class Users(models.Model):
    user_id = models.AutoField(primary_key=True)
    login = models.ForeignKey(Login, on_delete=models.CASCADE)
    first_name = models.CharField(max_length=50)
    last_name = models.CharField(max_length=50)
    house_name = models.CharField(max_length=100)
    place = models.CharField(max_length=100)
    landmark = models.CharField(max_length=100)
    pincode = models.CharField(max_length=10)
    phone = models.CharField(max_length=15)
    email = models.EmailField()

    class Meta:
        db_table = 'users'

class Complaints(models.Model):
    complaint_id = models.AutoField(primary_key=True)
    user = models.ForeignKey(Users, on_delete=models.CASCADE)
    complaint = models.TextField()
    reply = models.TextField(null=True, blank=True)
    date_time = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'complaints'

class OrderMaster(models.Model):
    order_master_id = models.AutoField(primary_key=True)
    user = models.ForeignKey(Users, on_delete=models.CASCADE)
    shop = models.ForeignKey(Shops, on_delete=models.CASCADE)
    date_time = models.DateTimeField(auto_now_add=True)
    total = models.DecimalField(max_digits=10, decimal_places=2)
    status = models.CharField(max_length=20)
    type = models.CharField(max_length=20)


    class Meta:
        db_table = 'order_master'

class OrderDetails(models.Model):
    order_details_id = models.AutoField(primary_key=True)
    order_master = models.ForeignKey(OrderMaster, on_delete=models.CASCADE)
    product = models.ForeignKey(Products, on_delete=models.CASCADE)
    quantity = models.IntegerField()
    amount = models.DecimalField(max_digits=10, decimal_places=2)

    class Meta:
        db_table = 'order_details'

class Ratings(models.Model):
    rating_id = models.AutoField(primary_key=True)
    user = models.ForeignKey(Users, on_delete=models.CASCADE)
    product = models.ForeignKey(Products, on_delete=models.CASCADE)
    rate = models.IntegerField()
    review = models.TextField()
    date_time = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'ratings'

class Notification(models.Model):
    notification_id = models.AutoField(primary_key=True)
    stock = models.ForeignKey('Stocks', on_delete=models.CASCADE)
    message = models.TextField()  # Message like "Stock for [Product] updated to X units"
    date = models.DateTimeField(auto_now_add=True)  # Timestamp for when notification was created

    class Meta:
        db_table = 'notification'

class Payment(models.Model):
    payment_id = models.AutoField(primary_key=True)
    shop = models.ForeignKey(Shops, on_delete=models.CASCADE)
    order_master = models.ForeignKey(OrderMaster, on_delete=models.CASCADE)
    user = models.ForeignKey(Users, on_delete=models.CASCADE)
    amount = models.DecimalField(max_digits=10, decimal_places=2)

    class Meta:
        db_table = 'payment'

class Offer(models.Model):
    offer_id = models.AutoField(primary_key=True)
    product = models.ForeignKey(Products, on_delete=models.CASCADE)
    offer_price = models.DecimalField(max_digits=10, decimal_places=2)
    start_date = models.DateField()
    end_date = models.DateField()
    status = models.CharField(max_length=20)

    class Meta:
        db_table = 'offer'


# New OTP model for storing temporary OTPs
class OTP(models.Model):
    otp_id = models.AutoField(primary_key=True)
    login = models.ForeignKey(Login, on_delete=models.CASCADE)
    otp = models.CharField(max_length=6)
    created_at = models.DateTimeField(auto_now_add=True)
    expires_at = models.DateTimeField()

    class Meta:
        db_table = 'otp'


class Admin_Payment(models.Model):
    apayment_id = models.AutoField(primary_key=True)
    shop = models.ForeignKey(Shops, on_delete=models.CASCADE)
    order_master = models.ForeignKey(OrderMaster, on_delete=models.CASCADE)
    user = models.ForeignKey(Users, on_delete=models.CASCADE)
    amount = models.DecimalField(max_digits=10, decimal_places=2)

    class Meta:
        db_table = 'admin_payment'