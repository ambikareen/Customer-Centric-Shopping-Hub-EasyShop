

from django.urls import path
from .import views
from django.conf import settings
from django.conf.urls.static import static



urlpatterns=[

    
    path("",views.home),
    path('register/shop/', views.register_shop, name='register_shop'),
    path('check_username/', views.check_username, name='check_username'),
    path('check_email/', views.check_email, name='check_email'),
    path('login/', views.login_view, name='login'),
    path('about/', views.about, name='about'),

    path('adm/', views.admin_dashboard, name='admin_dashboard'),
    path('shop/', views.shop_dashboard, name='shop_dashboard'),
    path('pcat/', views.pcat, name='pcat'),
    path('pro/', views.pro, name='pro'),
    path('product/<int:product_id>/remove/', views.remove_product, name='remove_product'),
    path('product/<int:product_id>/add-offer/', views.add_offer, name='add_offer'),
    path('offer/<int:offer_id>/update/', views.update_offer, name='update_offer'),
    path('offer/<int:offer_id>/toggle-status/', views.toggle_offer_status, name='toggle_offer_status'),
    path('offer/<int:offer_id>/remove/', views.remove_offer, name='remove_offer'),
    path('product/<int:product_id>/add-stock/', views.add_stock, name='add_stock'),
    path('stock/<int:stock_id>/update/', views.update_stock, name='update_stock'),
    path('/api/notifications/', views.get_notifications, name='get_notifications'),
  

    path('accept_shop/<int:shop_id>/', views.accept_shop, name='accept_shop'),
    path('reject_shop/<int:shop_id>/', views.reject_shop, name='reject_shop'),
    path('add_category/', views.add_category, name='add_category'),
    path('delete_category/<int:category_id>/', views.delete_category, name='delete_category'),
    path('reply_complaint/', views.reply_complaint, name='reply_complaint'),
    

    path('forgot_password', views.forgot_password, name='forgot_password'),
    path('reset_password', views.reset_password, name='reset_password'),

    path('/and_register', views.and_register, name='and_register'),
    path('/and_login', views.and_login, name='and_login'),
    path('/all_shop', views.all_shop, name='all_shop'),
    path('/all_products', views.all_products, name='all_products'),
    path('/notifi', views.notifi, name='notifi'),
    path('/user_pro', views.user_pro, name='user_pro'),
    path('/change_password', views.change_password, name='change_password'),
    path('/update_profile', views.update_profile, name='update_profile'),
    # path('/all_shop', views.all_shop, name='all_shop'),
    path('all_products/', views.all_products, name='all_products'),
    path('admin_view_payment/<id>', views.admin_view_payment, name='admin_view_payment'),

    path('/offer_products', views.offer_products, name='offer_products'),
    path('get_categories/', views.get_categories, name='get_categories'),
    # User Profile
    # path('user_pro', views.user_pro, name='user_pro'),
    path('delete_cart_item', views.delete_cart_item, name='delete_cart_item'),
    path('generate_bill', views.generate_bill, name='generate_bill'),
    path('sorder_history/', views.shop_order_history, name='shop_order_history'),
    path('admin_order/', views.admin_order, name='admin_order'),

     path('update_order_status/', views.update_order_status, name='update_order_status'),
     path('update_o_status', views.update_o_status, name='update_o_status'),

    path('verify_qr_code', views.verify_qr_code, name='verify_qr_code'),
    path('verify_payment', views.verify_payment, name='verify_payment'),
    # Cart System
    path('/get_or_create_pending_order', views.get_or_create_pending_order, name='get_or_create_pending_order'),
    path('add_to_cart', views.add_to_cart, name='add_to_cart'),
    path('/add_to_cart', views.add_to_cart, name='add_to_cart'),

    path('get_current_cart', views.get_current_cart, name='get_current_cart'),
    path('place_order', views.place_order, name='place_order'),
    path('order_history', views.order_history, name='order_history'),
    path('/get_stock', views.get_stock, name='get_stock'),
    path('/get_offer', views.get_offer, name='get_offer'),
    # Complaint System
    path('/submit_complaint', views.submit_complaint, name='submit_complaint'),
    path('/get_complaints', views.get_complaints, name='get_complaints'),
    path('update_quantity', views.update_quantity, name='update_quantity'),
    path('/product_details', views.product_details, name='product_details'),
    # Notifications
    path('/notifi', views.notifi, name='notifi'),

    path('/product_ratings', views.product_ratings, name='product_ratings'),
    path('submit_rating', views.submit_rating, name='submit_rating'),

    path('/get_user_rating/', views.get_user_rating, name='get_user_rating'),



]+ static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)



