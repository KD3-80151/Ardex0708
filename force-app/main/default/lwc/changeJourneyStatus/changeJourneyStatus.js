import { LightningElement, api, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
// import { CloseScreenEvent } from 'lightning/navigation';
import saveChanges from '@salesforce/apex/ChangeJourneyStatusController.saveChanges';
import getLeadData from '@salesforce/apex/ChangeJourneyStatusController.getLeadData';

export default class ChangeJourneyStatus extends LightningElement {
    @api recordId;
    @track record = {};
    @track isConnected = false;
    @track leadRecord = {};
    get showRnr() {
        return this.leadRecord?.Status !== 'RNR';
    }

    get showNotInterested() {
        return this.leadRecord?.Status !== 'Not interested';
    }

    connectedCallback() {
        debugger;
        getLeadData({ leadId: this.recordId })
            .then(result => {
                this.leadRecord = result;
                console.log('Lead data:', result);
            })
            .catch(error => {
                this.error = error;
                console.error('Error fetching lead:', error);
            });
    }

    handleChange(event) {
        debugger;
        let fieldName = event.target.name;
        let fieldValue = event.target.value;
        this.record[fieldName] = fieldValue;
        if(this.record.Status__c == 'Connected') {
            this.record.Status = 'Connected';
            this.isConnected = true;
            this.isNotConnected = false;
        }
        else if(this.record.Status__c == 'Not interested') {
            this.record.Status = 'Not interested';
            this.isConnected = false;
            this.isNotConnected = true;
        }else {

            this.record.Status = 'RNR';
            this.isConnected = false;
            this.isNotConnected = false;
        }
        this.record.Id = this.recordId;
        if(fieldName == 'Status__c' && fieldValue != 'Connected') {
            this.handleSave();
        }
    }

    handleSave(){
        saveChanges({record: this.record})
        .then(result => {
            if(result == 'Success') {
                this.showToast('Success','Record updated successfully','success');
                this.handleCancel();
            } else {
                this.showToast('Error','Error occured while updating record.','error');
                console.error(JSON.stringify(result))
            }
        })
        .catch(error => {
            console.error('Error occured while saving the changes ===> ' + JSON.stringify(error));
        })
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    handleCancel() {
        // this.dispatchEvent(new CloseActionScreenEvent());
        this.dispatchEvent(new CustomEvent('close'));
    }
}