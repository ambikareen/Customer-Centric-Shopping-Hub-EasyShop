from django import forms
from .models import Offer, Stocks

class OfferForm(forms.ModelForm):
    class Meta:
        model = Offer
        fields = ['offer_price', 'start_date', 'end_date', 'status']
        widgets = {
            'start_date': forms.DateInput(attrs={'type': 'date'}),
            'end_date': forms.DateInput(attrs={'type': 'date'}),
            'status': forms.Select(choices=[
                ('Active', 'Active'),
                ('Inactive', 'Inactive'),
            ]),
        }

class StockForm(forms.ModelForm):
    class Meta:
        model = Stocks
        fields = ['quantity']
        widgets = {
            'quantity': forms.NumberInput(attrs={'min': 0}),
        }