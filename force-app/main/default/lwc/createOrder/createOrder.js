import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import siteUrl from '@salesforce/label/c.Portal_URL'

export default class CreateOrder extends NavigationMixin(LightningElement) {
    @api recordId;
    
    connectedCallback() {
        debugger;
        if (!this.recordId) {
            this.recordId = this.getRecordIdFromURL();  
        }
        this[NavigationMixin.Navigate]({
            type: 'standard__webPage',
            attributes: {
                url: siteUrl + `/s/?leadId=${this.recordId}`
            }
        });
        this.closeQuickAction();
    }

    getRecordIdFromURL() {
        try {
            const href = window.location.href;
            const match = href.match(/\/lead\/([A-Za-z0-9]{15,18})/);
            return match ? match[1] : null;
        } catch (e) {
            console.error('Error parsing URL:', e);
        }
        return null;
    }

    closeQuickAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}