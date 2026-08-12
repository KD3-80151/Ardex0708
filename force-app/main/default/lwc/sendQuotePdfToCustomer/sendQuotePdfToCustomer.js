import { LightningElement, api, track, wire } from 'lwc';
import getQuoteEmailPreview from '@salesforce/apex/ArdexQuotePDFController.getQuoteEmailPreview';
import getAccountContactsForQuote from '@salesforce/apex/ArdexQuotePDFController.getAccountContactsForQuote';
import sendQuoteToCustomer from '@salesforce/apex/ArdexQuotePDFController.sendQuoteEmail';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';


export default class SendQuotePdfToCustomer extends LightningElement {
    _recordId;

    @track subject = '';
    @track htmlBody = '';
    @track plainTextBody = '';
    @track contacts = [];
    selectedContactId = '';
    loading = false;

    @api
    set recordId(value) {
        if (value && value !== this._recordId) {
            this._recordId = value;
            this.loadQuoteData();
        }
    }
    get recordId() {
        return this._recordId;
    }

    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }

        const recId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;

        if (recId && recId !== this._recordId) {
            this._recordId = recId;
            this.loadQuoteData();
        }
    }

    loadQuoteData() {
        this.loading = true;
        Promise.all([
            getQuoteEmailPreview({ quoteId: this._recordId }),
            getAccountContactsForQuote({ quoteId: this._recordId })
        ])
            .then(([preview, contacts]) => {
                this.subject = preview.subject;
                this.htmlBody = preview.htmlBody;
                this.plainTextBody = preview.plainTextBody;

                this.contacts = contacts.map(con => ({
                    label: con.Email ? `${con.Name} (${con.Email})` : con.Name,
                    value: con.Id
                }));

                this.selectedContactId = this.contacts.length === 1 ? this.contacts[0].value : '';
            })
            .catch(err => {
                this.showToast('Error', err.body?.message || err.message, 'error');
            })
            .finally(() => {
                this.loading = false;
            });
    }

    get hasNoContacts() {
        return this.contacts.length === 0;
    }

    get hasSingleContact() {
        return this.contacts.length === 1;
    }

    get hasMultipleContacts() {
        return this.contacts.length > 1;
    }

    get singleContactLabel() {
        return this.hasSingleContact ? this.contacts[0].label : '';
    }

    get disableSend() {
        return this.loading || this.hasNoContacts || !this.selectedContactId;
    }

    handleContactChange(e) {
        this.selectedContactId = e.detail.value;
    }

    handleSubjectChange(e) {
        this.subject = e.target.value;
    }

    handleSend() {
        if (this.hasNoContacts) {
            this.showToast('Error', 'No contact with an email address was found on the related Account.', 'error');
            return;
        }
        if (!this.selectedContactId) {
            this.showToast('Error', 'Please select a contact to send the quote to.', 'error');
            return;
        }

        this.loading = true;
        sendQuoteToCustomer({
            quoteId: this._recordId,
            contactId: this.selectedContactId,
            subject: this.subject,
            htmlBody: this.htmlBody,
            plainTextBody: this.plainTextBody
        })
        .then(res => {
            this.loading = false;
            this.showToast('Success', res, 'success');
            this.dispatchEvent(new CustomEvent('sent'));
            this.dispatchEvent(new CloseActionScreenEvent());
            this.closeQuickAction();
        })
        .catch(err => {
            this.loading = false;
            this.showToast('Error', err.body?.message || err.message, 'error');
        });
    }

    handleBack() {
        this.dispatchEvent(new CustomEvent('back'));
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    closeQuickAction() {
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
    handleBodyFocus() {
    // Clean leading empty blocks when user clicks into editor
    let value = this.htmlBody || '';
    value = this.cleanLeadingEmptyBlocks(value);
    this.htmlBody = value;
}

handleBodyChange(event) {
    let value = event.target.value || '';
    value = this.cleanLeadingEmptyBlocks(value);
    this.htmlBody = value;
}

// Utility to remove editor-inserted top gaps
cleanLeadingEmptyBlocks(value) {
    // Remove leading empty <p> blocks like <p><br></p> or <p>&nbsp;</p>
    value = value.replace(/^(<p>(?:&nbsp;|\s|<br\s*\/?>)*<\/p>)+/gi, '');

    // Remove leading <br> tags
    value = value.replace(/^(<br\s*\/?>\s*)+/gi, '');

    return value;
}

}
