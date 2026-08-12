import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { CloseActionScreenEvent } from 'lightning/actions';
import createShippingAddress from '@salesforce/apex/CreateShippingAddressOnAccount.createShippingAddress';

export default class AddAddressOnAccount extends LightningElement {
    @track addresses = [
        { id: 1, serialNumber: 1, street: '', city: '', state: '', country: '', postalCode: '' }
    ];

    @api recordId;
    get isSingleRow() {
    return (this.addresses?.length || 0) === 1;
}

    showToast(variant, message, title = 'Notification') {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant
            })
        );
    }

    addRow() {
        const newId = this.addresses.length + 1;
        this.addresses = [
            ...this.addresses,
            { id: newId, serialNumber: newId, street: '', city: '', state: '', country: '', postalCode: '' }
        ];
    }

    handleInputChange(event) {
        const index = event.target.dataset.index;
        const field = event.target.dataset.field;
        this.addresses[index][field] = event.target.value;
    }

    removeAddress(event) {
        
        const index = event.currentTarget.dataset.index;
        const removed = this.addresses[index];
        this.addresses.splice(index, 1);

        this.addresses = [...this.addresses].map((addr, i) => ({
            ...addr,
            serialNumber: i + 1
        }));

        if (removed) {
            this.showToast('warning', `Address ${removed.serialNumber} removed successfully!`);
        }
    }

    handleSaveAddresses() {
        if (this.addresses.length <= 0) {
            this.showToast('error', 'Please add at least one address!');
            return;
        }

        const invalid = this.addresses.some(
            addr => !addr.street || !addr.city || !addr.state || !addr.country || !addr.postalCode
        );
        if (invalid) {
            this.showToast('error', 'Please fill all the fields in the table!');
            return;
        }

        createShippingAddress({ accountId: this.recordId, addresses: this.addresses })
            .then(() => {
                this.showToast('success', 'Addresses Saved Successfully!');
                this.dispatchEvent(new CloseActionScreenEvent());
                this.dispatchEvent(new CustomEvent('closequickaction', { bubbles: true, composed: true }));
            })
            .catch(error => {
                console.error(error);
                this.showToast('error', 'Failed To Save Addresses!');
                this.dispatchEvent(new CloseActionScreenEvent());
                this.dispatchEvent(new CustomEvent('closequickaction', { bubbles: true, composed: true }));
            });
    }

    closeComp() {
        this.dispatchEvent(new CustomEvent('closequickaction', { bubbles: true, composed: true }));
    }
}