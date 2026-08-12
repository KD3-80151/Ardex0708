import { LightningElement, api, track } from 'lwc';
import saveConsumptions from '@salesforce/apex/ConsumptionController.saveConsumptions';
import getAllProducts from '@salesforce/apex/ConsumptionController.getAllProducts';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';

export default class ConsumptionManager extends LightningElement {
    @api recordId;
    @track allProducts = [];
    @track consumptionGroups = [
        {
            id: 1,
            name: '',
            rows: [
                { id: 1, srNo: 1, scope: '', productId: '', productName: '', consumption: '', showDropdown: false, filteredProducts: [] }
            ]
        }
    ];

    connectedCallback() {
        this.loadProducts();
    }

    async loadProducts() {
        try {
            this.allProducts = await getAllProducts();
        } catch (error) {
            this.showToast('Error', error.body?.message || error.message, 'error');
        }
    }

    handleGroupNameChange(event) {
        const gIndex = event.target.dataset.index;
        this.consumptionGroups[gIndex].name = event.target.value;
    }

    handleScopeChange(event) {
        const gIndex = event.target.dataset.gindex;
        const rIndex = event.target.dataset.rindex;
        this.consumptionGroups[gIndex].rows[rIndex].scope = event.target.value;
    }

    handleProductSearch(event) {
        const gIndex = event.target.dataset.gindex;
        const rIndex = event.target.dataset.rindex;
        const searchTerm = event.target.value.toLowerCase();

        const row = this.consumptionGroups[gIndex].rows[rIndex];
        row.productName = event.target.value;
        row.filteredProducts = this.allProducts.filter(prod => prod.Name.toLowerCase().includes(searchTerm));
        row.showDropdown = row.filteredProducts.length > 0;
        this.consumptionGroups = [...this.consumptionGroups];
    }

    selectProduct(event) {
        const gIndex = event.target.dataset.gindex;
        const rIndex = event.target.dataset.rindex;
        const pid = event.target.dataset.pid;
        const pname = event.target.dataset.pname;

        const row = this.consumptionGroups[gIndex].rows[rIndex];
        row.productId = pid;
        row.productName = pname;
        row.showDropdown = false;
        this.consumptionGroups = [...this.consumptionGroups];
    }

    handleConsumptionChange(event) {
        const gIndex = event.target.dataset.gindex;
        const rIndex = event.target.dataset.rindex;
        this.consumptionGroups[gIndex].rows[rIndex].consumption = event.target.value;
    }

    addGroup() {
        const newId = this.consumptionGroups.length + 1;
        this.consumptionGroups.push({
            id: newId,
            name: '',
            rows: [
                { id: 1, srNo: 1, scope: '', productId: '', productName: '', consumption: '', showDropdown: false, filteredProducts: [] }
            ]
        });
    }

    addRow(event) {
        const gIndex = event.target.dataset.gindex;
        const group = this.consumptionGroups[gIndex];
        const newRowId = group.rows.length + 1;
        group.rows.push({ id: newRowId, srNo: newRowId, scope: '', productId: '', productName: '', consumption: '', showDropdown: false, filteredProducts: [] });
        this.consumptionGroups = [...this.consumptionGroups];
    }

    deleteRow(event) {
        const gIndex = event.target.dataset.gindex;
        const rIndex = event.target.dataset.rindex;
        const rows = this.consumptionGroups[gIndex].rows;
        if(rows.length > 1) rows.splice(rIndex, 1);
        // Recompute srNo
        this.consumptionGroups[gIndex].rows.forEach((row, index) => row.srNo = index + 1);
        this.consumptionGroups = [...this.consumptionGroups];
    }

    async handleSubmit() {
        let finalRecords = [];

        this.consumptionGroups.forEach(group => {
            group.rows.forEach(row => {
                finalRecords.push({
                    Name: group.name || 'Unnamed Group',
                    Scope__c: row.scope,
                    Product__c: row.productId,
                    Consumption__c: row.consumption,
                    Case__c: this.recordId
                });
            });
        });

        try {
            await saveConsumptions({ records: finalRecords });
            this.showToast('Success', 'Consumption Records Saved Successfully', 'success');
             this.dispatchEvent(new CloseActionScreenEvent());
            // Reset
            this.consumptionGroups = [
                {
                    id: 1,
                    name: '',
                    rows: [
                        { id: 1, srNo: 1, scope: '', productId: '', productName: '', consumption: '', showDropdown: false, filteredProducts: [] }
                    ]
                }
            ];
        } catch(error) {
            this.showToast('Error', error.body?.message || error.message, 'error');
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({ title, message, variant })
        );
    }
}