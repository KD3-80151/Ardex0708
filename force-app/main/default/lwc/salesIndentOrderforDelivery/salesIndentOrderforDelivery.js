import { LightningElement, api,track } from 'lwc';
import updateOrderAndOpportunity from '@salesforce/apex/UpdateSalesIndentController.updateOrderAndOpportunity';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

export default class SalesIndentOrderforDelivery extends LightningElement {

    @api recordId;

       connectedCallback() {
        debugger;

        // Fallback if recordId is undefined
        if (!this.recordId) {
            this.recordId = this.getRecordIdFromURL();
        }

        console.log('Record Id:', this.recordId);

        if (this.recordId) {
            this.updateIndent();
        } else {
            console.error('Record Id not found');
        }
    }

    getRecordIdFromURL() {
        try {
            const href = window.location.href;
            const queryString = href.split('?')[1];

            if (queryString) {
                const params = queryString.split('&');
                for (let param of params) {
                    const [key, value] = param.split('=');
                    if (key === 'recordId') {
                        return value;
                    }
                }
            }
        } catch (e) {
            console.error('Error parsing URL:', e);
        }
        return null;
    }
    updateIndent() {
        debugger;
        updateOrderAndOpportunity({ recordId: this.recordId })
            .then(() => {
                debugger;
                this.showToast('Success', 'Order and Opportunity updated.', 'success');
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                console.error('Error:', error);
                this.showToast('Error', error.body.message, 'error');
                this.dispatchEvent(new CloseActionScreenEvent());
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({
            title,
            message,
            variant
        }));
    }

}