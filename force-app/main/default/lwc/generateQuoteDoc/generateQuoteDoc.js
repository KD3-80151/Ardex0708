import { LightningElement, api, wire, track } from 'lwc';
import getQuoteLineItems from '@salesforce/apex/GenerateQuoteDocController.getQuoteLineItems';
import generateEstimateDocument from '@salesforce/apex/GenerateQuoteDocController.generateEstimateDocument';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { CurrentPageReference } from 'lightning/navigation';

export default class GenerateQuoteDoc extends LightningElement {
    @api recordId;
    @track quoteLineItems = [];
    @track firstScreen = true;
    @track paginatedRecords = [];
    @track filteredProductsName = [];
    selectedItemMap = new Map();
    currencyIsoCode;
    showMergeModal = false;
    mergeName = '';
    mergeEnabled = false;
    
    @track noQLI = false;
    noQuoteLineItems = false;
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
    @wire(getQuoteLineItems, { quoteId: '$recordId' })
    wiredQLIs({ data, error }) {  
        console.log('wiredQLIs');
        if (data) {
            if (data.length === 0) {
                this.noQuoteLineItems = true;
                this.quoteLineItems = [];
                this.filteredProductsName = [];
                this.refreshPagination();
            } else {
                this.quoteLineItems = data.map(item => ({
                    id: item.Id,
                    productName: item.Product2.Name,
                    quantity: item.Quantity,
                    amount: item.UnitPrice * item.Quantity,
                    cgst: item.CGST__c,
                    sgst: item.SGST__c,
                    igst: item.IGST__c,
                    cgstAmount: item.CGST_Amount__c,
                    sgstAmount: item.SGST_Amount__c,
                    igstAmount: item.IGST_Amount__c,
                    isMerged: false,
                    originalIds: [item.Id],
                    isChecked: false
                }));
                console.log('this.quoteLineItems', this.quoteLineItems);
                this.noQuoteLineItems = false;
                this.currencyIsoCode = data.length > 0 ? data[0].Quote.CurrencyIsoCode : 'INR'; //todo 
                //!need to check every where on the basis of user currency iso code
            
                //this.currencyIsoCode = data[0].Quote.CurrencyIsoCode;
                this.filteredProductsName = [...this.quoteLineItems];
                this.refreshPagination();
            }
        } else if (error) {
            console.error('Error loading QLIs', error);
            this.noQuoteLineItems = true;
            this.quoteLineItems = [];
            this.filteredProductsName = [];
            this.refreshPagination();
        }
    }

    get totalAmount() {
        return this.quoteLineItems.reduce((sum, item) => sum + item.amount, 0);
    }

    get mergeEnabledDisabled() {
        return !(this.mergeEnabled);
    }

    refreshPagination() {
        // call paginator to recalc with page size 5
        // small delay ensures DOM has rendered the child component
        setTimeout(() => {
            const pagination = this.template.querySelector('c-custom-pagination-comp');
            if (pagination) {
                pagination.setPagination(5);
            }
        });
    }

    jobPaginationCallback(event) {
        const pageRecords = event.detail.recordToDisplay || [];
        // keep checkbox state consistent with selections
        const selectedIds = new Set(this.selectedItemMap.keys());
        this.paginatedRecords = pageRecords.map(item => ({
            ...item,
            isChecked: selectedIds.has(item.id) && !item.isMerged
        }));
    }

    handleCheckboxChange(event) {
        debugger;
        const id = event.target.dataset.id;
        const checked = event.target.checked;

        const item = this.quoteLineItems.find(i => i.id === id);
        if (event.target.checked) {
            this.selectedItemMap.set(id, item);
        } else {
            this.selectedItemMap.delete(id);
        }
        this.paginatedRecords = this.paginatedRecords.map(r =>
            r.id === id ? { ...r, isChecked: checked } : r
        );
        this.mergeEnabled = this.selectedItemMap.size >= 2;
    }

    handleMergeItems() {
        debugger;
        this.showMergeModal = true;
        this.firstScreen = false;
        this.mergeName = '';
    }

    handleMergeNameChange(event) {
        this.mergeName = event.target.value;
    }

    confirmMerge() {
        debugger;
        const items = Array.from(this.selectedItemMap.values());
        const totalQty = items.reduce((sum, i) => sum + i.quantity, 0);
        const totalCgst = items.reduce((sum, i) => sum + i.cgst, 0) / items.length;
        const totalSgst = items.reduce((sum, i) => sum + i.sgst, 0) / items.length;
        const totalIgst = items.reduce((sum, i) => sum + i.igst, 0) / items.length;
        const totalCGSTAmount= items.reduce((sum, i) => sum + i.cgstAmount, 0);
        const totalSgstAmount = items.reduce((sum, i) => sum + i.sgstAmount, 0);
        const totalIgstAmount = items.reduce((sum, i) => sum + i.igstAmount, 0);
        const totalAmt = items.reduce((sum, i) => sum + i.amount, 0);
        const merged = {
            id: 'merged_' + Date.now(),
            productName: this.mergeName,
            quantity: totalQty,
            amount: totalAmt,
            cgst: totalCgst,
            sgst: totalSgst,
            igst: totalIgst,
            cgstAmount: totalCGSTAmount,
            sgstAmount: totalSgstAmount,
            igstAmount: totalIgstAmount,
            isMerged: true,
            originalIds: items.map(i => i.id),
            isChecked: false
        };

        
        const originalIds = new Set(merged.originalIds);
        //this.quoteLineItems = this.quoteLineItems.filter(i => !this.selectedItemMap.has(i.id));
        this.quoteLineItems = this.quoteLineItems.filter(i => !originalIds.has(i.id));
        this.quoteLineItems.push(merged);
        this.selectedItemMap.clear();
        this.mergeEnabled = false;
        this.filteredProductsName = [...this.quoteLineItems];
        this.refreshPagination();
        
        this.showMergeModal = false;
        this.firstScreen = true;
    }

    handleUnmerge(event) {
        debugger;
        const mergeId = event.target.dataset.id;
        const mergedItem = this.quoteLineItems.find(i => i.id === mergeId);
        if (!mergedItem) return;
        const originals = mergedItem.originalIds || [];
        console.log('Original IDs to restore:', originals);
        getQuoteLineItems({ quoteId: this.recordId }).then(data => {
            const restored = data.filter(i => originals.includes(i.Id)).map(item => ({
                id: item.Id,
                productName: item.Product2.Name,
                quantity: item.Quantity,
                amount: item.UnitPrice * item.Quantity,
                cgst: item.CGST__c,
                sgst: item.SGST__c,
                igst: item.IGST__c,
                cgstAmount: item.CGST_Amount__c,
                sgstAmount: item.SGST_Amount__c,
                igstAmount: item.IGST_Amount__c,
                isMerged: false,
                originalIds: [item.Id],
                isChecked: false
            }));
            this.quoteLineItems = this.quoteLineItems.filter(i => i.id !== mergeId).concat(restored);
            
            originals.forEach(id => this.selectedItemMap.delete(id));
            this.mergeEnabled = this.selectedItemMap.size >= 2;

            this.filteredProductsName = [...this.quoteLineItems];
            this.refreshPagination();
        });
    }

    handleGenerateQuote() {
        debugger;
        const payload = this.quoteLineItems.map(i => ({
            productName: i.productName,
            quantity: i.quantity,
            amount: i.amount,
            cgst: i.cgst,
            sgst: i.sgst,
            igst: i.igst,
            cgstAmount: i.cgstAmount,
            sgstAmount: i.sgstAmount,
            igstAmount: i.igstAmount
        }));

        console.log('Sending payload:', JSON.stringify(payload));


        generateEstimateDocument({ quoteId: this.recordId, currencyIsoCode: this.currencyIsoCode, selectedItems: payload })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Quote Document and Line Items created successfully.',
                        variant: 'success'
                    })
                );
                this.dispatchEvent(new CloseActionScreenEvent());
                this.closeQuickAction();
            })
            .catch(err => {
                console.error(err);
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: 'Failed to generate Quote document.',
                        variant: 'error'
                    })
                );
            });
    }

    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();
    }

    handleCancelMerge() {
        this.showMergeModal = false;
        this.firstScreen = true;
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