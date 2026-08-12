import { LightningElement, track, api, wire } from 'lwc';
import Address from '@salesforce/resourceUrl/Address';
import getAddresses from '@salesforce/apex/DmsPortal_Controller.getAddressBookList';
import deleteAddress from '@salesforce/apex/DmsPortal_Controller.deleteAddress';

export default class DmsPortalAddressBook extends LightningElement {
    address = Address;
    @api get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value) {
        this._loggedAccount = value;
        this.loadData();
    }
    @track addresses = [];
    @track showAddAddressSidePanel = false;
    @track showEditAddressSidePanel = false;
    @track isLoading = false;
    @track formattedAddresses = [];
    // @track selectedAddr;

    loadData(){
        this.isLoading = true;
        getAddresses({accId: this.loggedAccount.Id})
        .then(result => {
            this.addresses = result;
            this.formattedAddresses = this.addresses.map(address => {
                let addr = address.Shipping_Address__c;
                let formattedShipAddr = addr
                    ? [
                        addr.street,
                        addr.city,
                        addr.state,
                        addr.postalCode,
                        addr.country
                    ]
                    .filter(part => part)
                    .join(', ')
                    : '';
                console.log('formattedShipAddr ---> ' + formattedShipAddr);
                return {
                    Id : address.Id,
                    Name : (address.Customer_First_Name__c ? address.Customer_First_Name__c + ' ' : '') + (address.Customer_Last_Name__c ? address.Customer_Last_Name__c : ''),
                    Phone : address.Customer_Phone__c,
                    address : formattedShipAddr,
                    selected : false
                }
            })
            this.isLoading = false;
        })
        .catch(error => {
            console.log(error);
            this.isLoading = false;
        });
    }

    handleDeleteAddress(event) {
        this.isLoading = true;
        let addrId = event.target.dataset.id;
        console.log('Address Id ---> ' + addrId);
        deleteAddress({addrId: addrId})
        .then(result => {
            if(result == 'Success') {
                this.loadData();
                this.isLoading = false;
            }else {
                console.error(result);
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.error('Error while deleting Address ---> ' + error);
            this.isLoading = false;
        });
    }

    editAddress(event) {
        debugger;
        let addrId = event.target.dataset.id;
        console.log('Address Id ---> ' + addrId);
        this.selecteAddr = this.addresses.find(addr => addr.Id == addrId);
        console.log('Address ---> ' + JSON.stringify(this.selecteAddr));
        this.showEditAddressSidePanel = true;
    }

    handleNewAddress(){
        debugger;
        this.showAddAddressSidePanel = true;
    }

    closeSidePanel(){
        debugger;
        this.showAddAddressSidePanel = false;
        this.showEditAddressSidePanel = false;
    }

    hideSidePanel(event) {
        this.showAddAddressSidePanel = event.detail;
        this.showEditAddressSidePanel = event.detail;
    }
}