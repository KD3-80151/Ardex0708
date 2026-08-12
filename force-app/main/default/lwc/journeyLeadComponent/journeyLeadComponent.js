import { LightningElement, api, track } from 'lwc';
// import getJourneyAndLeadDetails from '@salesforce/apex/JourneyController.getJourneyAndLeadDetails';
// import createJourney from '@salesforce/apex/JourneyController.createJourney';
// import getAllProducts from '@salesforce/apex/JourneyController.getAllProducts';
// import getPicklistValuesForJourney from '@salesforce/apex/JourneyController.getPicklistValuesForJourney';
// import { ShowToastEvent } from 'lightning/platformShowToastEvent';

// import { NavigationMixin } from 'lightning/navigation';

export default class JourneyLeadComponent extends NavigationMixin(LightningElement) {
//     @api recordId;
//     @track firstName;
//     @track lastName;
//     @track company;
//     @track phone;
//     @track source;
//     @track subsource;
//     @track leadId;
//     @track sourceOptions = [];
//     @track subsourceOptions = [];
//     @track customerTypeOptions = [];
//     @track businessUnitOptions = [];
//     @track selectedCustomerType;
//     @track selectedBusinessUnit;
//     @track email;
//     @track description;
//     @track pincode;
//     @track allProducts = [];
//     @track filteredProducts = [];
//     @track searchKey = '';
//     @track selectedProducts = []; 

//     fetchAllProducts() {
//     getAllProducts()
//         .then(result => {
//              debugger;
//             this.allProducts = result;        // Store all products
//             this.filteredProducts = result;   // Show all initially
//         })
//         .catch(error => {
//             console.error('Error fetching products:', error);
//         });
// }


//     handleInputChange1(event) {
//         debugger;
//         this.searchKey = event.target.value.toLowerCase();
//         if (this.searchKey.length > 0) {
//             this.filteredProducts = this.allProducts.filter(prod =>
//                 prod.Name.toLowerCase().includes(this.searchKey)
//             );
//         } else {
//             this.filteredProducts = [];
//         }
//     }

//     handleSelect(event) {
//          debugger;
//         const productId = event.currentTarget.dataset.id;
//         const product = this.allProducts.find(p => p.Id === productId);
//         if (!this.selectedProducts.find(p => p.Id === product.Id)) {
//             this.selectedProducts = [...this.selectedProducts, product];
//         }
//         this.searchKey = '';
//         this.filteredProducts = [];
//     }

//     removeProduct(event) {
//          debugger;
//         const productId = event.currentTarget.dataset.id;
//         this.selectedProducts = this.selectedProducts.filter(p => p.Id !== productId);
//     }

//     connectedCallback() {
//         debugger;
//         setTimeout(() => {
//             if (this.recordId == undefined) {
//                 const url = window.location.href;
//                 const match = url.match(/\/Journey__c\/([^/]+)/);
//                 if (match) {
//                     this.recordId = match[1];
//                     console.log('Record Id:', this.recordId);
//                 }
//             }
//             this.recordId = this.recordId;
//             this.loadJourneyDetails();
//             this.loadPicklistValues();
//             this.fetchAllProducts();

//         }, 800);
//     }

//     loadJourneyDetails() {
//         getJourneyAndLeadDetails({ journeyId: this.recordId })
//             .then(data => {
//                 debugger;
//                 this.leadId = data.leadId;
//                 this.firstName = data.firstName;
//                 this.lastName = data.lastName;
//                 this.company = data.company;
//                 this.phone = data.phone;
//                 this.source = data.source;
//                 this.subsource = data.subsource;
//                 this.email = data.email;
//                 this.description = data.description;
//                 this.selectedCustomerType = data.customerType;
//                 this.selectedBusinessUnit = data.businessUnit;
//                 this.pincode = data.postalCode;
//                 this.error = undefined;
//             })
//             .catch(error => {
//                 console.error('Error loading journey data:', error);
//                 this.error = error;
//             });
//     }

//     loadPicklistValues() {
//         getPicklistValuesForJourney()
//             .then(result => {
//                 debugger;
//                 if (result) {
//                     this.sourceOptions = this.mapToLabelValuePair(result['Source__c']);
//                     this.subsourceOptions = this.mapToLabelValuePair(result['Sub_Source__c']);
//                     this.customerTypeOptions = this.mapToLabelValuePair(result['Customer_type__c']);
//                     this.businessUnitOptions = this.mapToLabelValuePair(result['Business_Unit__c']);
//                 }
//             })
//             .catch(error => {
//                 console.error('Error loading picklist values:', error);
//             });
//     }

//     mapToLabelValuePair(list) {
//         debugger;
//         return list.map(item => ({
//             label: item,
//             value: item
//         }));
//     }


//     handleSourceChange(event) {
//         debugger;
//         this.source = event.detail.value;
//     }

//     handleSubsourceChange(event) {
//         debugger;
//         this.subsource = event.detail.value;
//     }
//     handleCustomerTypeChange(event) {
//         debugger;
//         this.selectedCustomerType = event.detail.value;
//     }

//     handleBusinessUnitChange(event) {
//         debugger;
//         this.selectedBusinessUnit = event.detail.value;
//     }
//     handleInputPostalChange(event) {
//         debugger;
//         this.pincode = event.target.value;
//     }

//     handleSave() {
//         debugger;
//         const productIds = this.selectedProducts.map(product => product.Id);
//         createJourney({
//             leadId: this.leadId, source: this.source, subsource: this.subsource, customerType: this.selectedCustomerType,
//             businessUnit: this.selectedBusinessUnit, postalCode: this.pincode,  productIds: productIds
//         })
//             .then((newJourneyId) => {
//                 this.dispatchEvent(
//                     new ShowToastEvent({
//                         title: 'Success',
//                         message: 'Journey created successfully',
//                         variant: 'success'
//                     })
//                 );
//                 this[NavigationMixin.Navigate]({
//                     type: 'standard__recordPage',
//                     attributes: {
//                         recordId: newJourneyId,
//                         objectApiName: 'Journey__c',
//                         actionName: 'view'
//                     }
//                 });
//             })
//             .catch(error => {
//                 this.dispatchEvent(
//                     new ShowToastEvent({
//                         title: 'Error',
//                         message: error.body?.message || error.message,
//                         variant: 'error'
//                     })
//                 );
//             });
//     }

//     handleCancel() {
//         debugger;
//         this.dispatchEvent(new CustomEvent('close'));
//     }

}