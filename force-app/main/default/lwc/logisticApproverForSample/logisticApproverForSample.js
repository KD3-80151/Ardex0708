import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CurrentPageReference } from 'lightning/navigation';
import { RefreshEvent } from 'lightning/refresh';
import updateSample from '@salesforce/apex/sampleApprovalController.updateSample';
import { getRecord } from 'lightning/uiRecordApi';
import SAMPLE_DISPATCH_DATE from '@salesforce/schema/Sample_Demo__c.Sample_Dispatch_Date__c';
import SAMPLE_REQUIRED_DATE from '@salesforce/schema/Sample_Demo__c.Sample_Required_Date__c';
import Logistic_Assignee from '@salesforce/schema/Sample_Demo__c.Logistic_Assignee__c';

import USER_ID from '@salesforce/user/Id'

export default class LogisticApproverForSample extends LightningElement {
    @api recordId;
    @track isRejected = false;
    @track sent = false;
    @track sample = {};
    @track rejectionReason = '';
    @track isShowModal = false;
    @track isEditable = false;
    @track originalSampleDispatchDate;
    @track requiredSampleDate;
    @track isAssignedLogisticAssignee = false;

    userId = USER_ID;
    

    @wire(getRecord, { recordId: '$recordId', fields: [SAMPLE_DISPATCH_DATE, SAMPLE_REQUIRED_DATE,Logistic_Assignee] })
    wiredRecord({ error, data }) {
        if (data) {
            this.originalSampleDispatchDate = data.fields.Sample_Dispatch_Date__c.value;
            this.requiredSampleDate = new Date(data.fields.Sample_Required_Date__c.value);
            this.sample.Sample_Dispatch_Date__c = this.originalSampleDispatchDate;
            this.isAssignedLogisticAssignee = data.fields.Logistic_Assignee__c.value == USER_ID;
        } else if (error) {
            console.error('Error loading record:', error);
        }
    }
    
    handleCheckboxChange(event) {
        this.isEditable = event.target.checked;
    }
    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!this.recordId && pageRef?.attributes?.recordId) {
            this.recordId = pageRef.attributes.recordId;
        }
    }
    handleDateChange(event) {
        this.sample.Sample_Dispatch_Date__c = event.target.value;
        this.sample.sampleDispatchDateChanged = this.sample.Sample_Dispatch_Date__c !== this.originalSampleDispatchDate;
        console.log('Date changed:', this.sample.sampleDispatchDateChanged);
    }
    handleChange(event) {
        this.rejectionReason = event.target.value;
    }

    handleClick(event) {
        debugger;
        // if(this.requiredSampleDate < new Date(this.sample.Sample_Dispatch_Date__c)) {
        //     this.showToast('Error', 'Sample Required Date cannot be less than Sample Dispatch Date!', 'error');
        //     return;
        // }
        this.sample.Id = this.recordId;
        var btnClicked = event.target.dataset.name;
        if(btnClicked == "acpt") { 
            this.sent = true;
            this.sample.Logistic_Approval__c = 'Accepted';
            this.sample.Previous_Sample_Dispatch_Date__c = this.sample.sampleDispatchDateChanged == true ? this.originalSampleDispatchDate : null;
            console.log('Sample to update:', JSON.stringify(this.sample));
            updateSample( { sample: this.sample, sampleDispatchDateChanged: this.sample.sampleDispatchDateChanged } )
            .then(() => {
                this.showToast('Success', 'Record Accepted', 'success');
                this.refreshView();
                this.clearForm();
                this.sent = false;
            })
            .catch(error => {
                console.error('Error updating Sample:', error);
                this.sent = false;
            });
        } else if(btnClicked == "rjct") {
            this.sample.Logistic_Approval__c = 'Rejected';
            this.isRejected = true;
        } else {
            this.sent = true;
            if(this.rejectionReason == null || this.rejectionReason == '') {
                this.showToast('Error', 'Please enter rejection reason', 'error');
                this.sent = false;
            } else {
                this.sample.Logistic_Rejection_Reason__c = this.rejectionReason;
                updateSample( { sample: this.sample, sampleDispatchDateChanged: this.sample.sampleDispatchDateChanged  } )
                .then(() => {
                    this.showToast('Success', 'Record Rejected', 'success');
                    this.refreshView();
                    this.clearForm();
                    this.sent = false;
                })
                .catch(error => {
                    console.error('Error updating Sample:', error);
                    this.sent = false;
                });
            }
        }
    }
    openPopUp(){
        this.isShowModal = true;
    }
    closePopUp(){
        this.isShowModal = false;
        this.isEditable = false;
    }

    clearForm() {
        this.sample = {};
        this.rejectionReason = '';
        this.isRejected = false;
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }

    refreshView() {
        this.dispatchEvent(new RefreshEvent());
    }
}