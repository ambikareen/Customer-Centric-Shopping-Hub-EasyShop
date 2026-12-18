EasyShop: Customer Centric Shopping Hub

A hybrid web and mobile platform that connects multiple physical shops into one system. Admins and shop owners work through a Django web portal, while customers shop through a Flutter mobile app. Customers can scan product QR codes, read sentiment-analysed reviews, find nearby shops, and order online for pick-up.

Features
Customer (Flutter mobile app)
Register and log in
Search products by name, filter by category, and sort by rating or by nearby shops
See a product's shelf location in the store (aisle, row and shelf)
Scan a product's QR code to view price, features, stock, offers, ratings and reviews
Add items to a cart, place orders and pay in the app
Order and pick-up: place an order remotely and get a notification when it is packed and ready
View active offers and purchase history
Rate and review products, and raise complaints
Shop owner (web portal)
Register a shop (activated after admin approval)
Add and manage products, with a QR code generated per product
Update stock and publish offers
Track and process orders
View customer feedback
Admin (web portal)
Approve shop registrations
Manage product categories
View customers, products, stocks and order details
Handle complaints and monitor activity across all shops
Review sentiment analysis (NLP)

Customer reviews are pre-processed with NLTK (tokenization, stop-word removal, lemmatization) and classified as positive, negative or neutral using a rule/lexicon-based approach. The sentiment result is combined with the star rating to sort and highlight well-reviewed products.

Tech stack
Layer	Technology
Web front end	HTML5, CSS3, JavaScript (ES6), Bootstrap
Back end	Python, Django 
Mobile app	Flutter, Dart
Database	MySQL
NLP	NLTK
Tools	Visual Studio Code, Git
Project structure
.
├── flutter_app/   # Flutter mobile app (customer)
├── myproject/     # Django project settings and URLs
├── myapp/         # Django app: back-end logic and database models
├── templates/     # HTML templates (admin and shop owner portal)
├── static/        # CSS, JavaScript and images
├── media/         # Uploaded files (product images, QR codes)
└── manage.py