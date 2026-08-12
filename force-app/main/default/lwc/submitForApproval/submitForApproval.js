import { LightningElement, api, wire } from 'lwc';
import submitForDivisionCodeApproval from '@salesforce/apex/AccountApprovalHandler.submitForDivisionCodeApproval';

//import updateRejectionReason from '@salesforce/apex/AccountApprovalHandler.updateRejectionReason';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

import getDivisionCodePicklistValues from '@salesforce/apex/AccountApprovalHandler.getDivisionCodePicklistValues';
import DIVISION_CODE_FIELD from '@salesforce/schema/Account.Division_Code__c';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { CurrentPageReference } from 'lightning/navigation';


export default class SubmitForApproval extends LightningElement {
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
    selectedValues = [];
    allPicklistOptions = [];
    existingCodes = new Set();
    error;
    isLoading = false;

    get isFinishDisabled() {
        return this.isLoading || this.selectedValues.length === 0;
    }

    get picklistOptions() {
        if (!this.allPicklistOptions) {
            return [];
        }
        return this.allPicklistOptions.filter(option => {
            return !this.existingCodes.has(option.value);
        });
    }


    @wire(getRecord, { recordId: '$recordId', fields: [DIVISION_CODE_FIELD] })
    wiredAccount({ error, data }) {
        if (data) {

            let currentDivisionValues = getFieldValue(data, DIVISION_CODE_FIELD);
            if (currentDivisionValues) {
                this.existingCodes = new Set(currentDivisionValues.split(';'));
            } else {
                this.existingCodes = new Set();
            }
            
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.showToast('Error Loading Data', error.body.message, 'error');
        }
    }

    @wire(getDivisionCodePicklistValues)
    wiredPicklistValues({ error, data }) {
        if (data) {
            console.log('Picklist data:'+ JSON.stringify(data));
            this.allPicklistOptions = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.allPicklistOptions = undefined;
        }
    }

    handleChange(event) {
        this.selectedValues = event.detail.value;
    }

    handleClick() {
        this.isLoading = true;

        submitForDivisionCodeApproval({ accountId: this.recordId, selectedCodes: this.selectedValues })
            .then(() => {
                this.showToast('Success', 'Approval submitted to Finance.', 'success');
                this.closeAction();
                this.closeQuickAction();
            })
            .catch(error => {
                this.isLoading = false;
                this.showToast('Error', error.body.message, 'error');
                this.closeAction();
                this.closeQuickAction();
            });
    }

    // Close the quick action panel
    handleClose() {
        this.closeAction();
        this.closeQuickAction();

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
    closeAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

//     handleClick() {
//         debugger;
//         submitForDivisionCodeApproval({ accountId: this.recordId })
//             .then(() => {
//                 this.dispatchEvent(new ShowToastEvent({
//                     title: 'Success',
//                     message: 'Approval submitted to Finance.',
//                     variant: 'success'
//                 }));
//                 this.dispatchEvent(new CloseActionScreenEvent());
//             })
//             .catch(error => {
//                 this.dispatchEvent(new ShowToastEvent({
//                     title: 'Error',
//                     message: error.body.message,
//                     variant: 'error'
//                 }));
//                  this.dispatchEvent(new CloseActionScreenEvent());
//             });
//     }

//     handleClose() {
//     debugger;
//     this.dispatchEvent(new CloseActionScreenEvent());
// }
}