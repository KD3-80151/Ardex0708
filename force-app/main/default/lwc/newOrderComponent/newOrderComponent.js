import { LightningElement, api,wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import siteUrl from '@salesforce/label/c.Portal_URL';
import { CurrentPageReference } from 'lightning/navigation';


export default class NewOrderComponent extends NavigationMixin(LightningElement) {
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
            this.recordId = this.getRecordIdFromURL();
        }
        this[NavigationMixin.Navigate]({
            type: 'standard__webPage',
            attributes: {
                url: siteUrl + `/s/?accId=${this.recordId}`
            }
        });
        this.closeQuickAction();
    }

    getRecordIdFromURL() {
        try {
            const href = window.location.href;
            const match = href.match(/\/account\/([A-Za-z0-9]{15,18})/);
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