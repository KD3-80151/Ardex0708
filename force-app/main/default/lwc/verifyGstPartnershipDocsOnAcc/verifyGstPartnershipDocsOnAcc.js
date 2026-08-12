import { LightningElement,api,wire,track } from 'lwc';
import accountContainsGstParspSubDocs from '@salesforce/apex/VerifyGstPartnershipDocsOnAccCOntroller.accountContainsGstParspSubDocs';
import captureVerifyDate from '@salesforce/apex/VerifyGstPartnershipDocsOnAccCOntroller.captureVerifyDate';
import captureRejectReason from '@salesforce/apex/VerifyGstPartnershipDocsOnAccCOntroller.captureRejectReason';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LOGISTIC_USER from '@salesforce/schema/Quote.Logistic_User__c';
import USER_ID from '@salesforce/user/Id'
import { getRecord } from 'lightning/uiRecordApi';
import getVerificationDocuments from '@salesforce/apex/VerifyGstPartnershipDocsOnAccCOntroller.getVerificationDocuments';
import { RefreshEvent } from 'lightning/refresh';
export default class VerifyGstPartnershipDocsOnAcc extends LightningElement {
    @track quoteId;
    @track hasDocs = false;
    @track showRejectReason = false;
    set recordId(value){
        this.quoteId = value;
        console.log('recordId --->'+this.recordId);
        this.checkDocs();
    }
    @api get recordId(){
        return this.quoteId;
    }
    userId = USER_ID;
    @track documents = [];
    @wire(getRecord, { recordId: '$quoteId', fields: [LOGISTIC_USER] })
    wiredRecord({ error, data }) {
        if (data) {
            this.isAssignedLogisticAssignee = data.fields.Logistic_User__c.value == this.userId;
        } else if (error) {
            console.error('Error loading record:', error);
        }
    }
    @track isAssignedLogisticAssignee = false;
    showToastEvent(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }
    async checkDocs(){
        debugger;
        console.log('quoteId --->'+this.quoteId);
        try{
            const result = await accountContainsGstParspSubDocs({
                quoteId:this.quoteId
            });

            this.hasDocs = result;

            if(this.hasDocs){

                this.documents =
                    await getVerificationDocuments({
                        quoteId:this.quoteId
                    });

                this.documents = this.documents.map(doc=>{

                    return{
                        ...doc,
                        isOpen:false,
                        icon:'utility:chevronright'
                    };

                });

            }
        }catch(error){
            console.error(error);
        }
    }
    async handleVerify(){
        debugger;
        try{
            const result = await captureVerifyDate({quoteId:this.quoteId});
            this.showRejectReason = false;
            console.log('result --->'+result);
            this.showToastEvent('Success','Document Verified Successfully','success');
            this.refreshView();
        }catch(error){
            this.showToastEvent('Error','Document Verification Failed','error');
            console.error(error);
        }
    }
    handleReject(){
        debugger;
        this.showRejectReason = true;
    }
    handleRejectReason(event){
        debugger;
        this.rejectReason = event.target.value;
    }
    handleRejectReasonSave(){
        debugger;
        if(this.rejectReason == null || this.rejectReason == ''){
            this.showToastEvent('Error','Please enter reject reason','error');
            return;
        }
        this.showRejectReason = false;
        this.captureRejectReason();
    }
    async captureRejectReason(){
        debugger;
        try{
            
            const result = await captureRejectReason({quoteId:this.quoteId,rejectReason:this.rejectReason});
            console.log('result --->'+result);
            this.showToastEvent('Success','Document Rejected Successfully','success');
            this.refreshView();
        }catch(error){
            this.showToastEvent('Error','Document Rejection Failed','error');
            console.error(error);
        }
    }
    toggleDocument(event){

        const id = event.currentTarget.dataset.id;

        this.documents = this.documents.map(doc=>{

            if(doc.documentId===id){

                doc.isOpen = !doc.isOpen;

                doc.icon =
                    doc.isOpen
                    ? 'utility:chevrondown'
                    : 'utility:chevronright';
            }

            return {...doc};

        });

    }
    previewFile(event){

        const url = event.currentTarget.dataset.url;

        window.open(url,'_blank');

    }
    refreshView() {
        this.dispatchEvent(new RefreshEvent());
    }
}