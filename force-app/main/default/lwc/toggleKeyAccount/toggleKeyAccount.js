import { LightningElement, api, wire ,track} from 'lwc';
import { getRecord, updateRecord } from 'lightning/uiRecordApi';
import KEY_ACCOUNT_FIELD from '@salesforce/schema/Account.Key_Account__c';
import ID_FIELD from '@salesforce/schema/Account.Id';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';


//import callWhenKeyAccountTrue from '@salesforce/apex/toggleKeyAccountController.assignAccountsBasisPincode';
import submitTheApproval from '@salesforce/apex/toggleKeyAccountController.submitTheApproval';


export default class ToggleKeyAccount extends LightningElement {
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
    keyAccountValue;
    isUpdated = false;
    @track approvalSubmitted = false;

    @wire(getRecord, { recordId: '$recordId', fields: [KEY_ACCOUNT_FIELD] })
    wiredAccount({ error, data }) {
        if (this.isUpdated) {
            return; // Prevent double execution
        }

        if (data) {
            this.keyAccountValue = data.fields.Key_Account__c.value;
            this.isUpdated = true; // Set flag before calling update
            this.toggleKeyAccount();
        } else if (error) {
            this.showToast('Error', 'Failed to fetch Key Account value', 'error');
        }
    }

    // toggleKeyAccount() {
    //     debugger;
    //     // Check if today's date is between Dec 1 and Dec 20
    //     const today = new Date();
    //     const year = today.getFullYear();
    //     const start = new Date(`${year}-07-01`);
    //     const end = new Date(`${year}-07-30`);

    //     // if (today < start || today > end) {
    //     //     this.showToast('Error', 'You can only toggle Key Account status between Dec 1st and Dec 20th.', 'error');
    //     //     this.closeQuickAction();
    //     //     return;
    //     // }

    //     const updatedValue = !this.keyAccountValue;

    //     const fields = {};
    //   //  fields[ID_FIELD.fieldApiName] = this.recordId;
    //   //  fields[KEY_ACCOUNT_FIELD.fieldApiName] = updatedValue;

    //   //  const recordInput = { fields };

    //     updateRecord()
    //         .then(() => {
    //             debugger;
    //             this.keyAccountValue = updatedValue;
    //             this.showToast('Success', `Key Account updated to ${updatedValue}`, 'success');

    //              if (updatedValue === true) {
    //                 submitTheApproval({ accountId: this.recordId})
    //                     .then(() => {
    //                        console.log('Submitted For Approval..');
    //                     })
    //                     .catch(err => {
    //                         this.showToast('Error', 'Apex error: ' + err.body.message, 'error');
    //                     });
    //             }

    //             this.closeQuickAction();
    //         })
    //         .catch(error => {
    //             this.showToast('Error', error.body.message, 'error');
    //         });
    // }


     toggleKeyAccount() {
        debugger;

         // Check if today's date is between Dec 1 and Dec 20
        const today = new Date();
        const year = today.getFullYear();
        const start = new Date(`${year}-07-01`);
        const end = new Date(`${year}-07-30`);

        if (today < start || today > end) {
             this.dispatchEvent(new CloseActionScreenEvent());
            this.showToast('Error', 'You can only toggle Key Account status between Dec 1st and Dec 20th.', 'error');
            this.closeQuickAction();
            this.closeQuickAction2();
            return;
        }
        
        submitTheApproval({ accountId: this.recordId })
            .then(() => {
                this.showToast('Success', 'Submitted for Approval successfully', 'success');
              //  this.closeQuickAction();
                 this.dispatchEvent(new CloseActionScreenEvent());
                 this.approvalSubmitted = true;
                 this.closeQuickAction2();

            })
            .catch(error => {
                this.showToast('Error', 'Apex error: ' + error.body.message, 'error');
            });
    }

     closeQuickAction2() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({
            title,
            message,
            variant
        }));
    }

    closeQuickAction() {
        this.dispatchEvent(new CustomEvent('CloseActionScreenEvent'));
    }
}