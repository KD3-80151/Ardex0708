import { LightningElement, api, track } from 'lwc';
import googleLogo from '@salesforce/resourceUrl/googleLogo';
import MyLocation from '@salesforce/resourceUrl/MyLocation';
import fetchAddressFromLatLong from '@salesforce/apex/DmsPortal_Controller.fetchAddressFromLatLong';
import addNewAddress from '@salesforce/apex/DmsPortal_Controller.addNewAddress';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class DmsReusableAddressPanel extends LightningElement {

    @api isAddressDetails = false;
    @api isEditAddressDetails = false;
    @api get addrDetail() {
        return this.shippingAddress;
    }
    set addrDetail(value) {
        this.shippingAddress = {...value};
    }
    @api loggedAccount;
    @track showAddressFields = false;
    @track searchText = '';
    @track showLocation = false;
    @track mapMarkers = [];
    @track resolvedAddress = '';
    @track shippingAddress = {};

    goggleLogo = googleLogo;
    MyLocation = MyLocation;

    closeSidePanel() {
        debugger;
        const customEvent = new CustomEvent('closesidepanel', {
            detail: false
        });
        this.dispatchEvent(customEvent);
    }

    handleChangeAddress(event) {
        event.target.setCustomValidity('');
        event.target.reportValidity();
        const { name, value } = event.target;
        this.shippingAddress[name] = value;
    }

    handleSearchChange(event) {
        this.searchText = event.target.value;
        console.log('Search text:', this.searchText);
    }

    handleSearchChange(event) {
        this.searchText = event.target.value;
    }

    // handleCurrentLocation() {
    //     console.log('Current location clicked!');
    //     navigator.geolocation.getCurrentPosition(
    //         (position) => {
    //             console.log('Latitude:', position.coords.latitude);
    //             console.log('Longitude:', position.coords.longitude);
    //         },
    //         (error) => {
    //             console.error('Error getting location:', error);
    //         }
    //     );
    // }

    handleCurrentLocation() {
        debugger;
        if (navigator.geolocation) {
            const watchId = navigator.geolocation.watchPosition(
                (position) => {
                    const { latitude, longitude, accuracy } = position.coords;
                    console.log('latitude ===> ' + latitude);
                    console.log('longitude ===> ' + longitude);
                    if (latitude && longitude) {
                        this.mapMarkers = [{ location: { Latitude: latitude, Longitude: longitude }, title: 'Current Location' }];
                        this.showLocation = true;
                        navigator.geolocation.clearWatch(watchId);
                        fetchAddressFromLatLong({ latitude: latitude, longitude: longitude })
                            .then((result) => {
                                const data = JSON.parse(result);
                                // console.log('Address data:', JSON.stringify(data));

                                if (data.features && data.features.length > 0) {
                                    const feature = data.features[0];
                                    this.resolvedAddress = feature?.place_name || 'Address not found';
                                    const context = feature.context || [];
                                    const extract = (prefix) => {
                                        const item = context.find(c => c.id?.startsWith(prefix));
                                        return item ? item.text : '';
                                    };

                                    this.shippingAddress = {
                                        ...this.shippingAddress,
                                        Building__c: feature?.text || '',
                                        LandMark__c: extract('neighborhood') || extract('locality'),
                                        Shipping_Address__Street__s: [
                                                                        feature?.text || '',
                                                                        extract('neighborhood') || extract('locality') || ''
                                                                    ].filter(Boolean).join(', '),
                                        Shipping_Address__PostalCode__s: extract('postcode'),
                                        Shipping_Address__City__s: extract('place') || extract('locality'),
                                        State__c: extract('region'),
                                        Shipping_Address__StateCode__s: extract('region', 'short_code'),
                                        Country__c: extract('country'),
                                        Shipping_Address__CountryCode__s: extract('country', 'short_code')
                                    };
                                }
                            })
                            .catch((error) => {
                                console.error('Error fetching address:', error);
                            });
                    }
                },
                (error) => {
                    console.error('Geolocation error:', error);
                    if (error.code === error.PERMISSION_DENIED) {
                        this.showToast('Location Required', 'Enable Location to get current location!!!', 'error');
                    }
                },
                { enableHighAccuracy: true, timeout: 20000, maximumAge: 0 }
            );
        }
    }

    // handleCurrentLocation() {
    //     debugger;
    //     if (navigator.geolocation) {
    //         navigator.geolocation.getCurrentPosition(
    //             (position) => {
    //                 const lat = position.coords.latitude;
    //                 const lng = position.coords.longitude;
    //                 this.mapMarkers = [
    //                     {
    //                         location: {
    //                             Latitude: lat,
    //                             Longitude: lng
    //                         },
    //                         title: 'Current Location'
    //                     }
    //                 ];
    //                 this.showLocation = true;
    //             },
    //             (error) => {
    //                 console.error('Error:', error);
    //             }
    //         );
    //     } else {
    //         console.error('Geolocation is not supported by this browser.');
    //     }
    // }

    getAddressFromCoords(lat, lng) {

        //  this.resolvedAddress = `Lat: ${lat.toFixed(4)}, Lng: ${lng.toFixed(4)}`;

    }

    changeLocation() {
        this.showLocation = false;
        this.mapMarkers = [];
        this.resolvedAddress = '';
    }

    enterCompleteAddress() {
        debugger;
        console.log('Enter complete address clicked');
        this.showAddressFields = true;
    }

    cancelOrderRecord() {
        console.log('Cancel clicked');
    }

    addAddress(event) {
        debugger;
        const dataName = event.target.dataset.name;
        const isValid = this.validateRequiredFieldsByDataName('shippingAdd');
        console.log('isValid:', isValid);
        if (isValid) {
            // this.shippingAddress.Id = this.addrDetail?.Id;
            // this.shippingAddress.Account__c = this.loggedAccount.Id;
            // const clone = {...this.shippingAddress};
            // delete clone.Shipping_Address__c;
            this.shippingAddress.Account__c = this.loggedAccount.Id;
            delete this.shippingAddress.Shipping_Address__c;
            addNewAddress({ address: this.shippingAddress })
                .then((result) => {
                    console.log('Address added successfully:', result);
                    this.shippingAddress = {};
                    // this.showToast('Success', 'Address added successfully!', 'success');
                    this.closeSidePanel();
                })
                .catch((error) => {
                    console.error('Error adding address:', error);
                });
        }
    }

    // closeSidePanel() {
    //     this.isAddressDetails = false;
    // }
    validateRequiredFieldsByDataName(dataName) {
        const fields = this.template.querySelectorAll(`[data-name="${dataName}"]`);
        let allValid = true;
        let missingFields = [];
        fields.forEach((field) => {
            const value = field.value !== undefined ? String(field.value).trim() : '';
            const isRequired = field.required;
            if (isRequired && !value) {
                allValid = false;
                const label = field.label || field.placeholder || field.name || 'Unnamed field';
                missingFields.push(label);
                if (typeof field.setCustomValidity === 'function') {
                    field.setCustomValidity('This field is required.');
                    field.reportValidity();
                }
            } else if (typeof field.setCustomValidity === 'function') {
                field.setCustomValidity('');
            }
        });
        if (!allValid) {
            // this.showToast('Missing Required Fields', 'Please fill out the following:\n' + missingFields.join(', '), 'error' );
            console.error('Missing Required Fields', 'Please fill out the following:\n' + missingFields.join(', '), 'error');
        }
        return allValid;
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }

}