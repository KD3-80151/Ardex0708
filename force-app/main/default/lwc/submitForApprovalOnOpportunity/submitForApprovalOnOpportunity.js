/**
 * @author Abhilash D R
 * @description LWC modal component for submitting an Opportunity's Products for approval.
 * This is used as a screen action on the Opportunity record page.
 */

import { api,wire } from 'lwc';
import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import submitOppForApproval from '@salesforce/apex/OpportunityProductHandler.submitOppForApproval';
import { getRecordNotifyChange } from 'lightning/uiRecordApi';
import { CurrentPageReference } from 'lightning/navigation';

export default class SubmitForApprovalOnOpportunity extends LightningElement {
    @api recordId;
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
    isLoading = false;

    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();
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
    handleSubmit() {
        this.isLoading = true;
        debugger;
        submitOppForApproval({ opportunityId: this.recordId })
            .then(result => {
                getRecordNotifyChange([{recordId: this.recordId}]);
                this.isLoading = false;
                this.showToast('Success', result, 'success');
                this.dispatchEvent(new CloseActionScreenEvent());
                this.closeQuickAction();
                setTimeout(() => {
                window.location.reload();
            }, 700);
            })
            .catch(error => {
                console.log('Error submitting for approval: ' + JSON.stringify(error));
                this.isLoading = false;
                this.showToast('Error', error.body.message, 'error');
                this.dispatchEvent(new CloseActionScreenEvent());
                this.closeQuickAction();
            });
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
}