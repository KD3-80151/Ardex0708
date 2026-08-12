import { LightningElement, track ,api, wire } from 'lwc';
import getRecordTypeNameForAccount from '@salesforce/apex/AssociatedAccountsController.getRecordTypeNameForAccount';
import getExistingAssociatedAccounts from '@salesforce/apex/AssociatedAccountsController.getExistingAssociatedAccounts';
import findAssociatedAccount from '@salesforce/apex/AssociatedAccountsController.findAssociatedAccount';
import saveAssociatedAccountsCombined from '@salesforce/apex/AssociatedAccountsController.saveAssociatedAccountsCombined';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import ACCOUNT_OBJECT from '@salesforce/schema/Account';
import { getRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';

export default class AssociatedAccounts extends LightningElement {

    @api recordId;
    @track rows = [];
    nextId = 1;

    @track disableSave = false;
    recordInitialized = false;
    @track deletedRows = [];
    @track accountRecordTypes = {};
    @track recordTypeId;
    @track filter;
    @track recordTypeFilterById = {};
    recordTypeFilterByName = {
        'Client': ['Channel partner', 'Contractor', 'Specifier'],
        'Channel partner': ['Channel partner']
    };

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

    @wire(getRecord, { recordId: '$recordId', fields: ['Account.RecordTypeId'] }) // Replace 'Account' with your objectApiName
    wiredRecord({ error, data }) {
        if (data) {
            this.recordTypeId = data.fields.RecordTypeId.value;
            this.updateFilter();
        } else if (error) {
            console.error('Error retrieving record type ID:', error);
        }
    }

    @wire(getObjectInfo, { objectApiName: ACCOUNT_OBJECT })
    wiredObjectInfo({ error, data }) {
        if (data) {
            let recordTypeInfos = data.recordTypeInfos;
            this.accountRecordTypes = Object.entries(recordTypeInfos).reduce((acc, [key, rtInfo]) => {
                acc[rtInfo.name] = rtInfo.recordTypeId;
                return acc;
            }, {});
            this.recordTypeFilterById = Object.entries(this.recordTypeFilterByName).reduce((acc, [parentName, childNames]) => {
                const parentId = this.accountRecordTypes[parentName];
                const childIds = childNames
                    .map(name => this.accountRecordTypes[name])
                    .filter(Boolean);
                if (parentId) {
                    acc[parentId] = childIds;
                }
                return acc;
            }, {});
        } else if (error) {
            console.error('Error retrieving object info:', error);
        }
    }

    updateFilter() {
        if (this.recordTypeId) {
            this.filter = {
                criteria: [
                    {
                        fieldPath: 'RecordTypeId',
                        operator: 'in',
                        value: this.recordTypeFilterById[this.recordTypeId]
                    },
                    {
                        fieldPath: 'Id',
                        operator: 'ne',
                        value: this.recordId
                    }
                ]
            };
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
        const objectType = 'Account';
        getExistingAssociatedAccounts({ recordId: this.recordId, objectType })
            .then(existingRecords => {
                if (existingRecords.length > 0) {
                    this.rows = existingRecords.map((rec, idx) => ({
                        id: this.nextId++,
                        accountId: rec.Associated_Account__c,
                        recordType: rec.Account__r.RecordType?.Name,
                        serial: idx + 1,
                        existingId: rec.Id,
                        primaryAccount : rec.Account__c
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
            serial: this.rows.length + 1 ,
            primaryAccount : this.recordId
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
        console.log('this.rows>>', this.rows);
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
                            isExisting: false ,
                            primaryAccount : this.recordId
                        };
                    }
                    return row;
                });
    
                return findAssociatedAccount({ accountId: selectedAccountId,primaryId : this.recordId });
            })
            .then(existingAA => {
                if (existingAA) {
                    const matchesRecord = (this.isProject && existingAA.Account__c === this.recordId) ||
                                        (!this.isProject && existingAA.Account__c === this.recordId);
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
        console.log('this.rows==>'+this.rows);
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
                Associated_Account__c: row.accountId,
                Account__c : this.recordId
            };

            rec.Account__c = this.recordId;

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
    
    closeQuickAction() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    handleCancel() {
        debugger;
    this.dispatchEvent(new CloseActionScreenEvent());
    this.closeQuickAction();
}

}