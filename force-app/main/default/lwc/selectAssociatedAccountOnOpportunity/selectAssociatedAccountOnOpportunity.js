import { LightningElement, track ,api, wire} from 'lwc';
import getRecordTypeNameForAccount from '@salesforce/apex/AssociatedAccountsManagerController.getRecordTypeNameForAccount';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
//import saveAssociatedAccountsOpp from '@salesforce/apex/AssociatedAccountsManagerController.saveAssociatedAccountsOpp';
import getExistingAssociatedAccounts from '@salesforce/apex/AssociatedAccountsManagerController.getExistingAssociatedAccounts';
import findAssociatedAccount from '@salesforce/apex/AssociatedAccountsManagerController.findAssociatedAccount';
import saveAssociatedAccountsCombined from '@salesforce/apex/AssociatedAccountsManagerController.saveAssociatedAccountsCombined';

import { CurrentPageReference } from 'lightning/navigation';


export default class SelectAssociatedAccountOnOpportunity extends LightningElement {
    @api recordId;
    @track rows = [];
    nextId = 1;

    // connectedCallback() {
    //     this.addRow();
    // }
    @track disableSave = false;
    recordInitialized = false;
    @track deletedRows = [];


    @wire(CurrentPageReference)
    getStateParameters(pageRef) {
        if (pageRef) {
            this.recordId = pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
        }
    }
    
    //todo - need to check with conneceted callback for id 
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
        debugger;
        const objectType = this.isProject ? 'Project' : 'Opportunity';
        getExistingAssociatedAccounts({ recordId: this.recordId, objectType })
            .then(existingRecords => {
                if (existingRecords.length > 0) {
                    this.rows = existingRecords.map((rec, idx) => ({
                        id: this.nextId++,
                        accountId: rec.Account__c,
                        recordType: rec.Account__r.RecordType?.Name,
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


        // connectedCallback() {
        //     debugger;
        //     const objectType = this.isProject ? 'Project' : 'Opportunity';
        //     getExistingAssociatedAccounts({ recordId: this.recordId, objectType })
        //         .then(existingRecords => {
        //             if (existingRecords.length > 0) {
        //                 this.rows = existingRecords.map((rec, idx) => ({
        //                     id: this.nextId++,
        //                     accountId: rec.Account__c,
        //                     recordType: rec.Account__r.RecordType?.Name,
        //                     serial: idx + 1,
        //                     existingId: rec.Id
        //                 }));
        //             } else {
        //                 this.addRow(); 
        //             }
        //         })
        //         .catch(error => {
        //             console.error('Error loading existing records:', error);
        //             this.addRow(); 
        //         });
        // }
        

    
    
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
        
    
        // handleChange(event) {
        //     debugger;
        //     const rowId = parseInt(event.target.dataset.index, 10);
        //     const selectedAccountId = event.detail.recordId;
    
        //     getRecordTypeNameForAccount({ accountId: selectedAccountId })
        //         .then(recordTypeName => {
        //             this.rows = this.rows.map(row => {
        //                 if (row.id === rowId) {
        //                     return {
        //                         ...row,
        //                         accountId: selectedAccountId,
        //                         recordType: recordTypeName
        //                     };
        //                 }
        //                 return row;
        //             });
        //         })
        //         .catch(error => {
        //             console.error('Error fetching record type:', error);
        //         });
        // }

        //todo not needed project , need to look later
        handleChange(event) {
            debugger;
            const rowId = parseInt(event.target.dataset.index, 10);
            const selectedAccountId = event.detail.recordId;
        
            const duplicate = this.rows.some(row => row.accountId === selectedAccountId && row.id !== rowId);
            if (duplicate) {
                this.showToast('Warning', 'This account is already selected in another row.', 'warning');
                this.disableSave = true;
                return;
            }
        
            this.disableSave = false;
        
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
        
    
    //   handleSave() {
    //     debugger;
    //         if (!this.recordId) {
    //             this.showToast('Error', 'Opportunity ID not found.', 'error');
    //             return;
    //         }
    
    //         const recordsToSave = this.rows
    //             .filter(row => row.accountId)
    //             .map(row => ({
    //                 Account__c: row.accountId,
    //                 Opportunity__c: this.recordId
    //             }));
    
    //         if (recordsToSave.length === 0) {
    //             this.showToast('Warning', 'Please select at least one account.', 'warning');
    //             return;
    //         }
    
    //         saveAssociatedAccountsOpp({ recordsToSave })
    //             .then(() => {
    //                 debugger;
    //                 this.showToast('Success', 'Associated Accounts created successfully.', 'success');
    //                 this.dispatchEvent(new CloseActionScreenEvent()); 
    //             })
    //             .catch(error => {
    //                 console.error('Save failed', error);
    //                 this.showToast('Error', 'Failed to save records.', 'error');
    //             });
    //     }
    

    handleSave() {
        debugger;
        if (this.disableSave) {
            this.showToast('Error', 'Please resolve the highlighted issues before saving.', 'error');
            return;
        }
    
        const toInsert = [];
        const toUpdate = [];
        const toDelete = this.deletedRows || [];
    
        // for (const row of this.rows) {
        //     if (!row.accountId) continue;
    
        //     let rec = {
        //         Id: row.existingId || null,
        //         Account__c: row.accountId
        //     };
    
        //     if (this.isProject) rec.Project__c = this.recordId;
        //     else rec.Opportunity__c = this.recordId;
    
        //     if (row.existingId) toUpdate.push(rec);
        //     else toInsert.push(rec);
        // }
        this.rows
        .filter(row => row.accountId)
        .forEach(row => {
            let rec = {
                Id: row.existingId || null,
                Account__c: row.accountId
            };

            if (this.isProject) {
                rec.Project__c = this.recordId;
            } else {
                rec.Opportunity__c = this.recordId;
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
            this.closeQuickAction();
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
}