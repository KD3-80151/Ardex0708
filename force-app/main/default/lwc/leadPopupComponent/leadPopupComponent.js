import { LightningElement,api,track,wire  } from 'lwc';
// import createJourneyOnExistingRec from '@salesforce/apex/leadController.createJourneyOnExistingRec';

// import createNewLead from '@salesforce/apex/leadController.createNewLead';
// import getAllProducts from '@salesforce/apex/leadController.getAllProducts';
// import modal from "@salesforce/resourceUrl/QuickActionCSS";
// import { loadStyle } from "lightning/platformResourceLoader";
// import LEAD_OBJECT from '@salesforce/schema/Lead';
// import LEAD_SOURCE from '@salesforce/schema/Lead.LeadSource';
// import SUB_SOURCE from '@salesforce/schema/Lead.Lead_Sub_Source__c'; 
// import JOURNEY_OBJECT from '@salesforce/schema/Journey__c';
// import CUSTOMER_Type from '@salesforce/schema/Journey__c.Customer_type__c';
// import { getPicklistValues, getObjectInfo } from 'lightning/uiObjectInfoApi';
// import { CloseActionScreenEvent } from 'lightning/actions';
// import { ShowToastEvent } from 'lightning/platformShowToastEvent';


export default class LeadPopupComponent extends LightningElement {
//     @track leadRecord = {
//         FirstName:'',
//         LastName:'',
//         Phone:'',
//         Company:'',
//         Email:'',
//         LeadSource:'',
//         Lead_Sub_Source__c:'',
//         Description:'',
//         DoNotCall:false,
//         PostalCode:'',
//     }

//     @api searchLead;
//      @api contacts;
//     @api leads;
//     @track noexistRecord = false;

//     @track searchPhone;
//     @track searchEmail;
            
//     @track emailDisable = false;
//     @track phoneDisable = false;

//     @track searchKey = '';
//     @track allProducts = [];
//     @track filteredProducts = [];
//     @track selectedProducts = [];


//     @track leadSourceOptions = [];
//     @track leadSubSourceOptions = [];
//     @track journeyCustomerType = [];

//     matchFound = false;

//     @wire(getObjectInfo, { objectApiName: LEAD_OBJECT })
//     leadObjectInfo;

//     @wire(getPicklistValues, {
//         recordTypeId: '$leadObjectInfo.data.defaultRecordTypeId',
//         fieldApiName: LEAD_SOURCE
//     })
//     wiredLeadSource({ data, error }) {
//         if (data) {
//             this.leadSourceOptions = data.values;
//         } else if (error) {
//             console.error('Error fetching Lead Source picklist', error);
//         }
//     }

//     @wire(getPicklistValues, {
//         recordTypeId: '$leadObjectInfo.data.defaultRecordTypeId',
//         fieldApiName: SUB_SOURCE
//     })
//     wiredSubSource({ data, error }) {
//         if (data) {
//             this.leadSubSourceOptions = data.values;
//         } else if (error) {
//             console.error('Error fetching Sub Source picklist', error);
//         }
//     }

//      @wire(getObjectInfo, { objectApiName: JOURNEY_OBJECT })
//     journeyObjectInfo;

//     @wire(getPicklistValues, {
//         recordTypeId: '$leadObjectInfo.data.defaultRecordTypeId',
//         fieldApiName: CUSTOMER_Type
//     })
//     wiredCustomerType({ data, error }) {
//         if (data) {
//             this.journeyCustomerType = data.values;
//         } else if (error) {
//             console.error('Error fetching Lead Source picklist', error);
//         }
//     }


//     connectedCallback() {
//     debugger;
//     loadStyle(this, modal);
//     console.log('this.leads ==>', this.leads);
//     console.log('this.contacts ==>', this.contacts);

//     if (this.searchLead !== undefined) {
//         const onlyNumbers = /^[0-9]+$/.test(this.searchLead);
//         const containsAtSymbol = this.searchLead.includes('@');

//         if (onlyNumbers) {
//             // Find matching contact by phone
//             const contactMatch = this.contacts?.find(contact => contact.Phone === this.searchLead);
//             if (contactMatch) {
//                 console.log('Phone match found in Contacts');
//                 this.phoneDisable = true;
//                 this.leadRecord = { ...this.leadRecord, Phone: contactMatch.Phone };
//             } else {
//                 // Find matching lead by phone
//                 const leadMatch = this.leads?.find(lead => lead.Phone === this.searchLead);
//                 if (leadMatch) {
//                     console.log('Phone match found in Leads');
//                     this.phoneDisable = true;
//                     this.leadRecord = { ...this.leadRecord, Phone: leadMatch.Phone };
//                 }else{
//                     this.noexistRecord = true;
//                     this.phoneDisable = true;
//                       this.leadRecord = { ...this.leadRecord, Phone: this.searchLead };
//                 }
//             }
//         } else if (containsAtSymbol) {
//             // Find matching contact by email
//             const contactMatch = this.contacts?.find(contact => contact.Email === this.searchLead);
//             if (contactMatch) {
//                 console.log('Email match found in Contacts');
//                 this.emailDisable = true;

//                 // Set email
//                 let newLeadRecord = { ...this.leadRecord, Email: contactMatch.Email };

//                 // If contact also has a phone, add it and disable phone input
//                 if (contactMatch.Phone) {
//                     newLeadRecord.Phone = contactMatch.Phone;
//                     this.phoneDisable = true;
//                 }

//                 this.leadRecord = newLeadRecord;
//                 console.log('leadRecord =>', this.leadRecord);

//             } else {
//                 // Find matching lead by email
//                 const leadMatch = this.leads?.find(lead => lead.Email === this.searchLead);
//                 if (leadMatch) {
//                     console.log('Email match found in Leads');
//                     this.emailDisable = true;
//                     this.leadRecord = { ...this.leadRecord, Email: leadMatch.Email };

//                     // If lead has phone also, populate it and disable
//                     if (leadMatch.Phone) {
//                         this.leadRecord = { ...this.leadRecord, Phone: leadMatch.Phone };
//                         this.phoneDisable = true;
//                     }
//                 }else{
//                     this.noexistRecord = true;
//                     this.emailDisable = true;
//                       this.leadRecord = { ...this.leadRecord, Email: this.searchLead };
                
//                 }
//             }
//         }
//     }
// }

//      @wire(getAllProducts)
//     wiredProducts({ data, error }) {
//         if (data) {
//             this.allProducts = data;
//             this.filteredProducts = data;
//         }
//     }

//     handleInputChange1(event) {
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



//     handleInputChange(event) {
//         debugger;
//         const field = event.target.name;
    
//         if (field === 'DoNotCall') {
//             this.leadRecord[field] = event.target.checked;
//         } else {
//             this.leadRecord[field] = event.target.value;
//         }
    
//         console.log('Updated leadRecord:', JSON.stringify(this.leadRecord));
//     }
    

//     handleSave(){
//         debugger;
//         if(this.leadRecord.LastName == null || this.leadRecord.LastName == ''){
//                this.showToast('Error', 'Last Name is mandatory.', 'error');
//             return;

//         }if(this.leadRecord.Company == null || this.leadRecord.Company == ''){
//              this.showToast('Error', 'Company is mandatory.', 'error');
//             return;

//         }if ((this.leadRecord.Phone == null || this.leadRecord.Phone.trim() === '') &&(this.leadRecord.Email == null || this.leadRecord.Email.trim() === '')) {
//              this.showToast('Error', 'Phone or Email is mandatory.', 'error');
//             return;
//         }
//         if(this.leadRecord.LeadSource == null || this.leadRecord.LeadSource == ''){
//               this.showToast('Error', 'Lead Source is mandatory.', 'error');
//             return;

//         }
      

//         console.log('leadRecord==>'+this.leadRecord);
//         //Only Create Journey if all fields are filled.
//         if((this.emailDisable || this.phoneDisable) && !this.noexistRecord){
            
//     createJourneyOnExistingRec({
//         contacts: this.contacts,
//         leads: this.leads,
//         leadObj: this.leadRecord,
//         interestProd: this.selectedProducts
//     })
//     .then(result => {
//         console.log('Journey created successfully');
//         // Show success toast or do more
//         this.leadRecord = {
//                 FirstName:'',
//                 LastName:'',
//                 MobilePhone:'',
//                 Company:'',
//                 Email:'',
//                 LeadSource:'',
//                 Lead_Sub_Source__c:'',
//                 Description:'',
//                 DoNotCall:false,
//                 PostalCode:''
//             }
//             this.dispatchEvent(new CustomEvent('firstevent', {
//                 detail: { message:result }
//             }));

//             this.closePopup();

//              this.showToast('Success', 'Journey created successfully!', 'success');
           
//     })
//     .catch(error => {
//         console.error('Error creating journey:', error);
//          this.showToast('Error', error.body?.message || 'Unknown error', 'error');
//     });
// }
//         else{

//             createNewLead({ leadObj: this.leadRecord ,interestProd : this.selectedProducts})
//         .then(result => {

//             if(result == 'EmailPhone'){
//                 this.showToast('Error', 'Email and Phone already exist in the system.', 'error');
//                 //alert('Email and Phone already Exist in The System..');
//                 return;
//             }else if(result == 'Email'){
//                 this.showToast('Error', 'Email already exists in the system.', 'error');

//                 //alert('Email  already Exist in The System..');
//                 return;
//             }else if(result == 'Phone'){
//                 this.showToast('Error', 'Phone already exists in the system.', 'error');
//                 // alert('Email  already Exist in The System..');
//                 return;
//             }
           
//             this.leadRecord = {
//                 FirstName:'',
//                 LastName:'',
//                 MobilePhone:'',
//                 Company:'',
//                 Email:'',
//                 LeadSource:'',
//                 Lead_Sub_Source__c:'',
//                 Description:'',
//                 DoNotCall:false,
//                 PostalCode:''
//             }
//             this.dispatchEvent(new CustomEvent('firstevent', {
//                 detail: { message:result }
//             }));

//             this.closePopup();

//              this.showToast('Success', 'Journey created successfully!', 'success');
           
//         })
//         .catch(error => {
//             console.error('Error inserting Lead:', error);

//              this.showToast('Error', error.body?.message || 'Unknown error', 'error');
            

            

            
            
//         });

//         }
        
       
//     }
    

//    showToast(title, message, variant) {
//     const evt = new ShowToastEvent({
//         title: title,
//         message: message,
//         variant: variant || 'info'  // default to 'info' if variant not provided
//     });
//     this.dispatchEvent(evt);
// }


//     closePopup() {
//        debugger;
       
//         this.dispatchEvent(new CustomEvent('closepopup'));
//     }

}