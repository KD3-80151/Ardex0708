import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

export default class UploadCPRecords extends LightningElement {
    @api recordId;

    handleSuccess() {
        this.showToast('Success', 'Fields updated successfully', 'success');
        this.closeQuickAction();
        this.dispatchEvent(new CustomEvent('close'));
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant,
            })
        );
    }

    closeQuickAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}