import { LightningElement, api, track, wire } from 'lwc';
import getRecordData from '@salesforce/apex/Renewcontroller.getRecordData';
import updateRenewExpirationDate from '@salesforce/apex/Renewcontroller.updateAndSubmitApproval';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';

export default class RenewEstimate extends LightningElement {
    @api recordId;
    @track expirationDate = '';
    @track renewExpirationDate = '';
    @track isSaving = false;
    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }
 
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
 
        if (recordId && recordId !== this.recordId) {
            this.recordId = recordId;
        }
    }
    @wire(getRecordData, { recordId: '$recordId' })
    wiredRecord({ error, data }) {
        if (data) {
            this.expirationDate = data.ExpirationDate ? data.ExpirationDate : '';
            this.renewExpirationDate = data.Renew_Expiration_Date__c ? data.Renew_Expiration_Date__c : '';
        } else if (error) {
            console.error(error);
            this.expirationDate = '';
            this.renewExpirationDate = '';
        }
    }

    handleDateChange(event) {
        this.renewExpirationDate = event.target.value;
    }

    async handleSaveClick() {
    if (!this.renewExpirationDate) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: 'Please enter a Renew Expiration Date.',
                variant: 'error'
            })
        );
        return;
    }

    // Check if approval is already sent
    if (this.approvalStatus === 'Pending' || this.approvalStatus === 'Submitted') {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Approval Already Sent',
                message: 'Approval has already been submitted for this record.',
                variant: 'warning'
            })
        );
        return;
    }

    this.isSaving = true;
    try {
        const dateParts = this.renewExpirationDate.split('-');
        const apexDate = new Date(dateParts[0], dateParts[1] - 1, dateParts[2]);

        await updateRenewExpirationDate({
            recordId: this.recordId,
            renewDate: apexDate
        });

        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Renew Expiration Date updated successfully!',
                variant: 'success'
            })
        );

        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();

    } catch (error) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error updating record',
                message: error.body ? error.body.message : error.message,
                variant: 'error'
            })
        );
    } finally {
        this.isSaving = false;
    }
}
    closeQuickAction() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
}