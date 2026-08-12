import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import getPicklistValuesApex from '@salesforce/apex/UtilityClass.getPicklistValue';
import updateSampleAndOpportunity from '@salesforce/apex/acceptRejectSampleController.updateSampleAndOpportunity';

export default class AcceptRejectSample extends LightningElement {
    @api recordId;
    @track stages;
    @track sampleRec = {};
    @track isRejected = false;

    connectedCallback() {
        getPicklistValuesApex({ objName: 'Sample_Demo__c', fieldName: 'Sub_Stage__c' })
            .then(result => {
                this.stages = Object.entries(result).map(([label, value]) => ({ label, value }));
            });
    }

    handleChange(event) {
        const id = event.target.dataset.id;
        const value = event.target.value;
        if(id == 'Sub_Stage__c') {
            this.sampleRec.Sub_Stage__c = value;
            this.isRejected = value == 'Reject' ? true : false;
        }else if(id == 'Rejected_Reason__c') {
            this.sampleRec.Rejected_Reason__c = value;
        }
    }

    handleSubmit() {
        const subStage = this.sampleRec?.Sub_Stage__c || null;
        const rejectedReason = this.sampleRec?.Rejected_Reason__c || null;

        updateSampleAndOpportunity({ 
            sampleId: this.recordId, 
            subStage: subStage, 
            rejectedReason: rejectedReason 
        })
        .then(() => {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Record updated successfully!',
                    variant: 'success'
                })
            );
            this.dispatchEvent(new CloseActionScreenEvent());
            this.dispatchEvent(new CustomEvent('close'));
        })
        .catch(error => {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error updating records',
                    message: error.body.message,
                    variant: 'error'
                })
            );
            console.error('Update error: ', error);
        });
    }
}