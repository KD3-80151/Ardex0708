import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation'; 
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import { CloseActionScreenEvent } from 'lightning/actions';

export default class SubmitToSAP extends LightningElement {
    @api recordId;
    @track fields = {};

    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!this.recordId && (pageRef?.state?.recordId || pageRef.attributes?.recordId)) {
            this.recordId = pageRef?.state?.recordId || pageRef.attributes?.recordId;
          //  this.fields['Id'] = this.recordId;
          //  this.fields['SAP_Submitted_Date_Time__c'] = new Date().toISOString();
            this.updateSAPRecord();
        }
    }

    updateSAPRecord() {
        debugger;

         this.showToast('Success', 'Record submitted to SAP', 'success');
         this.closeQuickAction();
        // const recordInput = { fields: this.fields };
        // updateRecord(recordInput)
        //     .then(() => {
               
        //         this.closeQuickAction();
        //     })
        //     .catch(error => {
        //         this.showToast('Error', error.body.message, 'error');
        //         this.closeQuickAction();
        //     });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant,
            })
        );
    }
    closeQuickAction() {
        debugger;
        this.dispatchEvent(new CloseActionScreenEvent());
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );

    }
}