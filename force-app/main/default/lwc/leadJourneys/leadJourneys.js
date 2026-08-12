import { LightningElement,track,api,wire } from 'lwc';
// import createNewJourney from '@salesforce/apex/leadController.createNewJourney';
// import getAllProducts from '@salesforce/apex/leadController.getAllProducts';
// import modal from "@salesforce/resourceUrl/QuickActionCSS";
// import { loadStyle } from "lightning/platformResourceLoader";
// import LEAD_OBJECT from '@salesforce/schema/Lead';
// import LEAD_SOURCE from '@salesforce/schema/Lead.LeadSource';
// import SUB_SOURCE from '@salesforce/schema/Lead.Lead_Sub_Source__c'; // Replace with actual API name
// import JOURNEY_OBJECT from '@salesforce/schema/Journey__c';
// import CUSTOMER_Type from '@salesforce/schema/Journey__c.Customer_type__c';
// import BUSINESS_UNIT from '@salesforce/schema/Journey__c.Business_Unit__c';


// import { getPicklistValues, getObjectInfo } from 'lightning/uiObjectInfoApi';
export default class LeadJourneys extends LightningElement {

//     @api selectedRecord;
//     @api selectedType;
//     @track pincode;
//     @track journey ={};
//     @track isContact = false;

//     @track leadSourceOptions = [];
//     @track leadSubSourceOptions = [];
//       @track journeyCustomerType = [];
//       @track journeybusinessUnit = [];

    
//     @track searchKey = '';
//     @track allProducts = [];
//     @track filteredProducts = [];
//     @track selectedProducts = [];
 

//      @wire(getObjectInfo, { objectApiName: LEAD_OBJECT })
//         leadObjectInfo;
    
//         @wire(getPicklistValues, {
//             recordTypeId: '$leadObjectInfo.data.defaultRecordTypeId',
//             fieldApiName: LEAD_SOURCE
//         })
//         wiredLeadSource({ data, error }) {
//             if (data) {
//                 this.leadSourceOptions = data.values;
//             } else if (error) {
//                 console.error('Error fetching Lead Source picklist', error);
//             }
//         }
    
//         @wire(getPicklistValues, {
//             recordTypeId: '$leadObjectInfo.data.defaultRecordTypeId',
//             fieldApiName: SUB_SOURCE
//         })
//         wiredSubSource({ data, error }) {
//             if (data) {
//                 this.leadSubSourceOptions = data.values;
//             } else if (error) {
//                 console.error('Error fetching Sub Source picklist', error);
//             }
//         }

        
//      @wire(getObjectInfo, { objectApiName: JOURNEY_OBJECT })
//     journeyObjectInfo;

//     @wire(getPicklistValues, {
//         recordTypeId: '$journeyObjectInfo.data.defaultRecordTypeId',
//         fieldApiName: CUSTOMER_Type
//     })
//     wiredCustomerType({ data, error }) {
//         debugger;
//         if (data) {
            
//             this.journeyCustomerType = data.values;
//             console.log('journeyCustomerType==>'+this.journeyCustomerType);
//         } else if (error) {
//             console.error('Error fetching Lead Source picklist', error);
//         }
//     }

//     @wire(getPicklistValues, {
//         recordTypeId: '$journeyObjectInfo.data.defaultRecordTypeId',
//         fieldApiName: BUSINESS_UNIT
//     })
//     wiredCustomerType({ data, error }) {
//         if (data) {
//             this.journeybusinessUnit = data.values;
//         } else if (error) {
//             console.error('Error fetching Lead Source picklist', error);
//         }
//     }


// @wire(getAllProducts)
//     wiredProducts({ data, error }) {
//         if (data) {
//             this.allProducts = data;
//             this.filteredProducts = data;
//         }
//     }
       

//     @api openPopup() {
//         this.template.querySelector('.popup').classList.remove('slds-hide');
//     }

//     connectedCallback() {
//         debugger;
//         loadStyle(this, modal);
//         console.log('journeyCustomerType==>'+this.journeyCustomerType);

//          this.journeyCustomerType = [
//             { label: 'Client', value: 'Client' },
//             { label: 'Contractor', value: 'Contractor' },
//             { label: 'Channel partner', value: 'Channel partner' },
//             { label: 'Specifier', value: 'Specifier' }
//         ];

//         this.journey = {};

//         if(this.selectedType == 'Contact'){
//             this.isContact = true;
//         }

//         if(this.selectedRecord){
//             // if (this.selectedRecord?.Journeys__r?.length > 0) {
//             //     this.journey = this.selectedRecord.Journeys__r[0];
               
//             //  }
//             //  if (Object.keys(this.journey).length === 0) {
//             //   this.journey = {}; 
//                    if (this.selectedRecord.FirstName) {
//                     this.journey.First_Name__c = this.selectedRecord.FirstName;
//                 }

//                 if (this.selectedRecord.LastName) {
//                     this.journey.Last_Name__c = this.selectedRecord.LastName;
//                 }
//                 // if (this.selectedRecord.Id != null && this.selectedType == 'Contact') {
//                 //     this.journey.Contact__c = this.selectedRecord.Id;
//                 // }else{
//                 //     this.journey.Lead__c = this.selectedRecord.Id;
//                 // }

//                 if (this.selectedRecord.Email) {
//                     this.journey.Email__c = this.selectedRecord.Email;
//                 }
        
//                 if (this.selectedRecord.Phone) {
//                     this.journey.Mobile__c = this.selectedRecord.Phone;
//                 }

//                 if (this.selectedType === 'Lead') {
//                     this.journey.Company__c = this.selectedRecord.Company || '';
//                     this.journey.Lead__c = this.selectedRecord.Id;
//                 }
//                 // if (this.selectedRecord.Company) {
//                 //     this.journey.Company__c = this.selectedRecord.Company;
//                 // }
        
//                 if (this.selectedRecord.LeadSource) {
//                     this.journey.Source__c = this.selectedRecord.LeadSource;
//                 }
        
//                 if (this.selectedRecord.Lead_Sub_Source__c) {
//                     this.journey.Sub_Source__c = this.selectedRecord.Lead_Sub_Source__c;
//                 }

               
        
//                 if (this.selectedType === 'Contact') {
//                     this.journey.Contact__c = this.selectedRecord.Id;
//                     this.journey.Company__c = this.selectedRecord.Account?.Name || '';
//                 } 
//                 if (this.selectedRecord.Description) {
//                     this.journey.Description__c = this.selectedRecord.Description;
//                     console.log('description::>>>'+this.selectedRecord.Description);
//                 }
                
//                 else {
//                     this.journey.Lead__c = this.selectedRecord.Id;
//                 }
//          console.log('this.journey==>'+this.journey);
    
//     }
// }

//     handleInputChange(event) {
//         debugger;
//         const field = event.target.name;
//         const value = event.target.value;
//         this.journey = { ...this.journey, [field]: value };
//     }

//      handleInputChange1(event) {
//         this.searchKey = event.target.value.toLowerCase();
//         if (this.searchKey.length > 0) {
//             this.filteredProducts = this.allProducts.filter(prod =>
//                 prod.Name.toLowerCase().includes(this.searchKey)
//             );
//         } else {
//             this.filteredProducts = [];
//         }
//     }
//     handleInputPostalChange(event){
//         debugger;
//         this.pincode = event.target.value;
//     }

//     handleSelect(event) {
//         debugger;
//         const productId = event.currentTarget.dataset.id;
//         const product = this.allProducts.find(p => p.Id === productId);

//         if (!this.selectedProducts.find(p => p.Id === product.Id)) {
//             this.selectedProducts = [...this.selectedProducts, product];
//         }

//         this.searchKey = '';
//         this.filteredProducts = [];
//     }

//     removeProduct(event) {
//         debugger;
//         const productId = event.currentTarget.dataset.id;
//         this.selectedProducts = this.selectedProducts.filter(p => p.Id !== productId);
//     }



//     handleSave(){
//         debugger;
//         createNewJourney({jouObj : this.journey,objType: this.selectedType,interestProd : this.selectedProducts,pin : this.pincode}).then(result => {
//             console.log('Journey inserted successfully. Id:', result);
//             this.closePopup();
            
//         })  .catch(error => {
//             console.error('Error inserting Lead:', error);
//         });
       

//     }

    

//     closePopup() {
//         debugger;
        
//          this.dispatchEvent(new CustomEvent('closepopup'));
         
         
//      }





}