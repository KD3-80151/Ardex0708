import { LightningElement,track,api,wire } from 'lwc';
// import updateLeadJourney from '@salesforce/apex/leadController.updateLeadJourney';
// import updateContactJourney from '@salesforce/apex/leadController.updateContactJourney';
// import modal from "@salesforce/resourceUrl/QuickActionCSS";
// import { loadStyle } from "lightning/platformResourceLoader";
// import LEAD_OBJECT from '@salesforce/schema/Lead';
// import LEAD_SOURCE from '@salesforce/schema/Lead.LeadSource';
// import SUB_SOURCE from '@salesforce/schema/Lead.Lead_Sub_Source__c'; // Replace with actual API name
// import { getPicklistValues, getObjectInfo } from 'lightning/uiObjectInfoApi';

export default class EditLead extends LightningElement {

    // @api selectedRecord;
    // @api selectedType;
    // @track journey ={};
    // @track isContact = false;

    // @track leadSourceOptions = [];
    // @track leadSubSourceOptions = [];

    //  @wire(getObjectInfo, { objectApiName: LEAD_OBJECT })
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

   

    // connectedCallback() {
    //     debugger;
    //     loadStyle(this, modal);

    //     if(this.selectedRecord != null){
    //         console.log('this.selectedRecord==>'+this.selectedRecord);
    //      }if(this.selectedType == 'Contact'){
    //         this.isContact = true;
    //      }
         
    
    // }

    // handleInputChange(event) {
    //     debugger;
    //     const field = event.target.name;
    //     const value = event.target.value;
    //     this.selectedRecord = { ...this.selectedRecord, [field]: value };
    // }

    // handleSave(){
    //     debugger;
    //     if(this.selectedType != 'Contact'){

    //         updateLeadJourney({updateLeadRec : this.selectedRecord}).then(result => {
    //         console.log('Journey inserted successfully. Id:', result);
    //         this.closePopup();
            
    //     })  .catch(error => {
    //         console.error('Error inserting Lead:', error);
    //     });

    //     }else{

    //          updateContactJourney({updateContactRec : this.selectedRecord}).then(result => {
    //         console.log('Journey inserted successfully. Id:', result);
    //         this.closePopup();
            
    //     })  .catch(error => {
    //         console.error('Error inserting Lead:', error);
    //     });

    //     }
        

        

        
       

    // }

    

    // closePopup() {
    //     debugger;
        
    //      this.dispatchEvent(new CustomEvent('closepopup'));
         
         
    //  }

}