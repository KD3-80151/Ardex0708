import { LightningElement, api, wire, track } from 'lwc';
import getAccountDocuments from '@salesforce/apex/DmsPortal_Controller.getAccountDocuments';

export default class DmsPortalDocuments extends LightningElement {
    @track documentData = {};
    @track _loggedAccount = {};
    @track documentCategories = [];
    @track categoryList = [];
    @track selectedCategoryIndex = 0;
    @track previewUrl;
    @track isLoading = false;
    @api get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value) {
        this._loggedAccount = value;
        if(value) {
            this.loadData();
        }
    }

    get hasCategories() {
        return this.categoryList && this.categoryList.length > 0;
    }

    get hasDocs() {
        return this.currentDocs && this.currentDocs.length > 0;
    }
    loadData() {
        this.isLoading = true;
        getAccountDocuments({ accountId: this.loggedAccount.Id })
            .then((result) => {
                this.documentData = result;
                this.categoryList = Object.keys(result).map((key, idx) => ({
                    name: key,
                    className: idx === 0 ? 'nav-link active' : 'nav-link',
                }));
                this.isLoading = false;
            })
            .catch((error) => {
                console.error('Error fetching documents:', error);
                this.isLoading = false;
            });
    }

    get currentDocs() {
        const selectedCategory = this.categoryList[this.selectedCategoryIndex]?.name;
        return this.documentData[selectedCategory];
    }

    selectCategory(event) {
        const index = parseInt(event.currentTarget.dataset.index, 10);
        this.selectedCategoryIndex = index;
        // Update class names
        this.categoryList = this.categoryList.map((cat, idx) => ({
            ...cat,
            className: idx === index ? 'nav-link active fw-bold' : 'nav-link',
        }));
        this.previewUrl = null;
    }

    handleDocClick(event) {
        this.previewUrl = event.currentTarget.dataset.url;
        if (this.previewUrl) {
            window.open(this.previewUrl, '_blank'); // Open in new tab
        }
    }
}