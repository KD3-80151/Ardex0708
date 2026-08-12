import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createFollowUpTaskOnOppAndQuote from '@salesforce/apex/FollowUpController.createFollowUpTaskOnOppAndQuote';
import { CloseActionScreenEvent } from 'lightning/actions';

export default class FollowUpDateOnOppQuote extends LightningElement {
    @api recordId;

    selectedValue;
    calculatedDate;

    options = [
        { label: '1 Day', value: '1_day' },
        { label: '2 Days', value: '2_day' },
        { label: '3 Days', value: '3_day' },
        { label: '7 Days', value: '7_day' },
        { label: '2 Weeks', value: '2_week' },
        { label: '3 Months', value: '3_month' },
        { label: '6 Months', value: '6_month' }
    ];

    connectedCallback() {
        if (!this.recordId) {
            const url = window.location.href;
            const match = url.match(/\/Opportunity\/([^/]+)/);
            if (match) {
                this.recordId = match[1];
            }
            const match2 = url.match(/\/Quote\/([^/]+)/);
            if (match2) {
                this.recordId = match2[1];
            }
        }
    }

    handleChange(event) {
        this.selectedValue = event.detail.value;
        this.calculateNextFollowUpDate();
    }

    handleCommentsChange(event) {
        this.comments = event.detail.value;

    }

    calculateNextFollowUpDate() {
        const today = new Date();
        let nextDate = new Date(today);

        switch (this.selectedValue) {
            case '1_day': nextDate.setDate(today.getDate() + 1); break;
            case '2_day': nextDate.setDate(today.getDate() + 2); break;
            case '3_day': nextDate.setDate(today.getDate() + 3); break;
            case '7_day': nextDate.setDate(today.getDate() + 7); break;
            case '2_week': nextDate.setDate(today.getDate() + 14); break;
            case '3_month': nextDate.setMonth(today.getMonth() + 3); break;
            case '6_month': nextDate.setMonth(today.getMonth() + 6); break;
        }

        this.calculatedDate = nextDate.toISOString().split('T')[0]; // YYYY-MM-DD
    }

    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();
    }

    handleSave() {
        if (!this.calculatedDate) {
            this.showToast('Error', 'Please select a duration', 'error');
            return;
        }

        createFollowUpTaskOnOppAndQuote({
            recId: this.recordId,
            dueDate: this.calculatedDate,
            followUpLabel: `Follow Up On: ${this.calculatedDate}`,
            comments: this.comments
        })
            .then(() => {
                this.showToast('Success', 'Follow-up task created', 'success');
                this.dispatchEvent(new CloseActionScreenEvent());
                this.closeQuickAction();
            })
            .catch(error => {
                const message = error?.body?.message || 'Unknown error';
                this.showToast('Error creating task', message, 'error');
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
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