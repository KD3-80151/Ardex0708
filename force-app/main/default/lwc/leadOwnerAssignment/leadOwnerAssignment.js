import { LightningElement, api,wire } from 'lwc';
import getLeadOwner from '@salesforce/apex/TerritoryAssignmentUtility.getLeadOwner';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';

export default class LeadOwnerAssignment extends LightningElement {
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
    connectedCallback() {
        debugger;
         if (!this.recordId) {
        const url = window.location.href;
        const match = url.match(/([a-zA-Z0-9]{15,18})/);
        if (match) {
            this.recordId = match[1];
            console.warn('recordId derived from URL:', this.recordId);
        }
    }

    if (this.recordId) {
        this.assignLeadOwner();
    } else {
        console.error('No recordId available');
    }
    }

    assignLeadOwner() {
        debugger;
        getLeadOwner({ leadId: this.recordId })
            .then(result => {
                console.log('Result from Apex:', result);

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Lead Owner Assignment',
                        message: result,
                        variant: result.includes('successfully') ? 'success' : 'warning'
                    })
                );

                this.dispatchEvent(new CloseActionScreenEvent());
                this.closeQuickAction();
            })
            .catch(error => {
                console.error('Error from Apex:', error);

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: error.body?.message || 'Unknown error',
                        variant: 'error'
                    })
                );

                this.dispatchEvent(new CloseActionScreenEvent());
                this.closeQuickAction();
            });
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