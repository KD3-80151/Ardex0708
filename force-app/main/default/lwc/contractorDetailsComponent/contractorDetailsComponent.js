import { LightningElement, api, wire } from 'lwc';
import { getRecord, updateRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import CONTRACTOR_FIELD from '@salesforce/schema/Opportunity.Contractor_Details__c';
import ID_FIELD from '@salesforce/schema/Opportunity.Id';
import { CurrentPageReference } from 'lightning/navigation';

export default class ContractorDetailsComponent extends LightningElement {
    @api recordId;
    contractorBoxes = [];
    boxIdCounter = 0;
    showSuccessMessage = false;
    errorMessage = '';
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
    @wire(getRecord, { recordId: '$recordId', fields: [CONTRACTOR_FIELD] })
    wiredRecord({ error, data }) {
        if (data) {
            this.initializeBoxes(data);
        } else if (error) {
            console.error('Error loading record:', error);
        }
    }

    connectedCallback() {
        if (this.contractorBoxes.length === 0) {
            this.addInitialBox();
        }
    }

    initializeBoxes(record) {
        const contractorDetails = record.fields.Contractor_Details__c.value;
        
        if (contractorDetails) {
            const values = contractorDetails.split(',').map(val => val.trim());
            this.contractorBoxes = values.map((value, index) => ({
                id: this.boxIdCounter++,
                label: `Contractor ${index + 1}`,
                value: value,
                isFirstBox: index === 0
            }));
        } else {
            this.addInitialBox();
        }
    }

    addInitialBox() {
        this.contractorBoxes = [{
            id: this.boxIdCounter++,
            label: 'Contractor 1',
            value: '',
            isFirstBox: true
        }];
    }

    handleInputChange(event) {
        const boxId = parseInt(event.target.dataset.id);
        const newValue = event.target.value;
        
        this.contractorBoxes = this.contractorBoxes.map(box => {
            if (box.id === boxId) {
                return { ...box, value: newValue };
            }
            return box;
        });
    }

    handleAddBox(event) {
        const newBox = {
            id: this.boxIdCounter++,
            label: `Contractor ${this.contractorBoxes.length + 1}`,
            value: '',
            isFirstBox: false
        };
        
        this.contractorBoxes = [...this.contractorBoxes, newBox];
    }

    handleDeleteBox(event) {
        const boxId = parseInt(event.target.dataset.id);
        
        if (this.contractorBoxes.length === 1) {
            return;
        }
        
        this.contractorBoxes = this.contractorBoxes.filter(box => box.id !== boxId);
        
        this.contractorBoxes = this.contractorBoxes.map((box, index) => ({
            ...box,
            label: `Contractor ${index + 1}`,
            isFirstBox: index === 0
        }));
    }

    handleSave() {
        this.showSuccessMessage = false;
        this.errorMessage = '';

        const contractorValues = this.contractorBoxes
            .map(box => box.value)
            .filter(value => value.trim() !== '')
            .join(', ');

        const fields = {};
        fields[ID_FIELD.fieldApiName] = this.recordId;
        fields[CONTRACTOR_FIELD.fieldApiName] = contractorValues;

        const recordInput = { fields };

        updateRecord(recordInput)
            .then(() => {
                this.showSuccessMessage = true;
                this.showToast('Success', 'Contractor details saved successfully', 'success');
                
                setTimeout(() => {
                    this.dispatchEvent(new CloseActionScreenEvent());
                    this.closeQuickAction();
                }, 1000);
            })
            .catch(error => {
                this.errorMessage = error.body ? error.body.message : 'An error occurred while saving';
                this.showToast('Error', this.errorMessage, 'error');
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
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
}