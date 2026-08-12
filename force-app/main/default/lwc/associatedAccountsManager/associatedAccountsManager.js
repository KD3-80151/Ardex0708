import { LightningElement, track ,api, wire } from 'lwc';
import getRecordTypeNameForAccount from '@salesforce/apex/AssociatedAccountsManagerController.getRecordTypeNameForAccount';
//import saveAssociatedAccounts from '@salesforce/apex/AssociatedAccountsManagerController.saveAssociatedAccounts';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

import getExistingAssociatedAccounts from '@salesforce/apex/AssociatedAccountsManagerController.getExistingAssociatedAccounts';
import findAssociatedAccount from '@salesforce/apex/AssociatedAccountsManagerController.findAssociatedAccount';
import saveAssociatedAccountsCombined from '@salesforce/apex/AssociatedAccountsManagerController.saveAssociatedAccountsCombined';

import { CurrentPageReference } from 'lightning/navigation';

export default class AssociatedAccountsManager extends LightningElement {
    @api recordId;
    @track rows = [];
    nextId = 1;

    @track disableSave = false;
    recordInitialized = false;
    @track deletedRows = [];

    //todo not needed opportunity , need to look later , 
    //!! look if it is managebale by connectedcallback

        @wire(CurrentPageReference)
        getStateParameters(currentPageReference) {
            if (currentPageReference) {
                this.recordId = currentPageReference.state.recordId;
            }
        }

        renderedCallback() {
            debugger;
            console.log('renderedCallback fired');
        console.log('recordId:', this.recordId);
            if (this.recordId && !this.recordInitialized) {
                this.recordInitialized = true;
                this.loadAssociatedAccounts();
            }
        }
            
        loadAssociatedAccounts() {
            const objectType = this.isProject ? 'Opportunity' : 'Project';
            getExistingAssociatedAccounts({ recordId: this.recordId, objectType })
                .then(existingRecords => {
                    if (existingRecords.length > 0) {
                        this.rows = existingRecords.map((rec, idx) => ({
                            id: this.nextId++,
                            accountId: rec.Associated_Account__c,
                            recordType: rec.Associated_Account__r.RecordType?.Name,
                            serial: idx + 1,
                            existingId: rec.Id
                        }));
                    } else {
                        this.addRow();
                    }
                })
                .catch(error => {
                    console.error('Error loading associated accounts:', error);
                    this.addRow(); // fallback
                });
        }

    addRow() {
        debugger;
        const newRow = {
            id: this.nextId++,
            accountId: '',
            recordType: '',
            serial: this.rows.length + 1 
        };

        this.rows = [...this.rows, newRow];
    }

    removeRow(event) {
        debugger;
        const idToRemove = parseInt(event.target.dataset.index, 10);
        
        const rowToRemove = this.rows.find(row => row.id === idToRemove);
    
        if (rowToRemove && rowToRemove.existingId) {
            this.deletedRows.push(rowToRemove.existingId);
        }
        
        if (this.rows.length > 1) {
            this.rows = this.rows
                .filter(row => row.id !== idToRemove)
                .map((row, idx) => ({ ...row, serial: idx + 1 }));
        }
    }

    handleChange(event) {
        debugger;
        const rowId = parseInt(event.target.dataset.index, 10);
        const selectedAccountId = event.detail.recordId;
    
        const duplicate = this.rows.some(row => row.accountId === selectedAccountId && row.id !== rowId);
        console.log('duplicate::>>', duplicate);
        if (duplicate) {
            this.showToast('Warning', 'This account is already selected in another row.', 'warning');
            this.disableSave = true;
            return;
        }
    
        this.disableSave = false;
    
        //! later see it , if opp id is required or not 
        getRecordTypeNameForAccount({ accountId: selectedAccountId })
            .then(recordTypeName => {
                this.rows = this.rows.map(row => {
                    if (row.id === rowId) {
                        return {
                            ...row,
                            accountId: selectedAccountId,
                            recordType: recordTypeName,
                            isExisting: false 
                        };
                    }
                    return row;
                });
    
                return findAssociatedAccount({ accountId: selectedAccountId });
            })
            .then(existingAA => {
                if (existingAA) {
                    const matchesRecord = (this.isProject && existingAA.Project__c === this.recordId) ||
                                          (!this.isProject && existingAA.Opportunity__c === this.recordId);
                    if (matchesRecord) {
                        this.showToast('Warning', 'Associated Account already exists for this record.', 'warning');
                        this.disableSave = true;
                    } else {
                        this.rows = this.rows.map(row => {
                            if (row.id === rowId) {
                                return { ...row, existingId: existingAA.Id };
                            }
                            return row;
                        });
                    }
                }
            })
            .catch(error => {
                console.error('Error:', error);
            });
    }


    handleSave() {
        debugger;
        if (this.disableSave) {
            this.showToast('Error', 'Please resolve the highlighted issues before saving.', 'error');
            return;
        }
    
        //todo not needed opportunity , need to look later
        const toInsert = [];
        const toUpdate = [];
        const toDelete = this.deletedRows || [];
        this.rows
        .filter(row => row.accountId)
        .forEach(row => {
            let rec = {
                Id: row.existingId || null,
                Associated_Account__c: row.accountId
            };

            if (this.isProject) {
                rec.Opportunity__c = this.recordId;
                
            } else {
                rec.Project__c = this.recordId;
            }

            if (row.existingId) {
                toUpdate.push(rec);
            } else {
                toInsert.push(rec);
            }
            
        });

        saveAssociatedAccountsCombined({
            toInsert,
            toUpdate,
            toDelete
        }).then(() => {
            this.showToast('Success', 'Records saved successfully.', 'success');
            this.dispatchEvent(new CloseActionScreenEvent());
        }).catch(error => {
            console.error('Save failed', error);
            this.showToast('Error', 'Failed to save records.', 'error');
        });
    }
    


    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    handleCancel() {
        debugger;
    this.dispatchEvent(new CloseActionScreenEvent());
}
  
}