import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation'; 
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { updateRecord } from 'lightning/uiRecordApi';
import { CloseActionScreenEvent } from 'lightning/actions';

export default class SubmitForSAP extends LightningElement {
    @api recordId;
    @track fields = {};

    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!this.recordId && (pageRef?.state?.recordId || pageRef.attributes?.recordId)) {
            this.recordId = pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
            this.fields['Id'] = this.recordId;
            this.fields['Order_Status_External__c'] = 'Submitted';
            var today = new Date();
            this.fields['SAP_Submitted_Date__c'] = today.toISOString().split('T')[0];
        }
    }

    connectedCallback() {
        const recordInput = { fields: this.fields };
        updateRecord(recordInput)
            .then(() => {
                this.showToast('Success', 'Record submitted for SAP', 'success');
                this.closeQuickAction();
            })
            .catch(error => {
                this.showToast('Error', error.body.message, 'error');
            });
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }

    closeQuickAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}