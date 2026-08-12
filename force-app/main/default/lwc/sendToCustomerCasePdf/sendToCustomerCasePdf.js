import { LightningElement,api,wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import sendCaseToCustomer from '@salesforce/apex/OnsiteSamplingController.sendCaseToCustomer';

export default class SendToCustomerCasePdf extends LightningElement {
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
            this.handleSendToCustomer();
        }
    }
    async handleSendToCustomer() {
        try {
            const result = await sendCaseToCustomer({ caseId: this.recordId });
            this.dispatchEvent(new ShowToastEvent({
            title: 'Email sent',
            message: result,
            variant: 'success'
            }));
            this.closeQuickAction();
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
            title: 'Error sending email',
            message: error?.body?.message || 'Failed to send the case email.',
            variant: 'error'
            }));
            this.closeQuickAction();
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