import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import submitApproval from '@salesforce/apex/sampleApprovalController.submitApproval';

export default class SampleApproval extends LightningElement {
    @api recordId;
    @track firstCall = true;

    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!this.recordId && (pageRef?.state?.recordId || pageRef.attributes?.recordId)) {
            this.recordId = pageRef.state.recordId || pageRef.attributes?.recordId;
        }
    }
    renderedCallback() {
        if (this.firstCall && this.recordId) {
            this.firstCall = false;
            this.submitApproval();
        }
    }

    submitApproval(){
        submitApproval({ sampleId: this.recordId })
            .then((result) => {
                if(result.includes('success')){
                    this.showToast('Success', result, 'success');
                }else {
                    this.showToast('Error', result, 'error');
                }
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
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
}