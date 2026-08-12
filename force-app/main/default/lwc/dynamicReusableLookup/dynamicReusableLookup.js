import { LightningElement, api, track } from 'lwc';

export default class DynamicReusableLookup extends LightningElement {
    @api label = '';
    @api userList = []; 
    @api required = false; 
    
    @track searchKeyword = '';
    @track selectedRecords = [];
    @track searchResults = [];
    @track showDropdown = false;
    @track noResults = false;

    handleFocus() {
        this.showDropdown = true;
        this.searchKeyword = '';
        this.searchResults = [...this.userList];
        this.noResults = false;
    }

    handleBlur() {
        this.showDropdown = false;
        this.searchResults = [];
    }

    handleKeyChange(event) {
        debugger;
        this.searchKeyword = event.target.value;
        const keyword = this.searchKeyword.toLowerCase();

        const filtered = this.userList.filter(user =>
            user.Name && user.Name.toLowerCase().includes(keyword)
        );

        this.searchResults = filtered;
        this.noResults = filtered.length === 0;

        if (filtered.length === 0 && this.isValidEmail(this.searchKeyword)) {
            this.searchResults = [{
                Id: null,
                Name: this.searchKeyword,
                Email: this.searchKeyword,
                isExternal: true
            }];
            this.noResults = false;
        }
    }

    handleKeyDown(event) {
        if (event.key === 'Enter' && this.isValidEmail(this.searchKeyword)) {
            const externalRecord = {
                Id: null,
                Name: this.searchKeyword,
                Email: this.searchKeyword,
                isExternal: true
            };
            this.selectedRecords = [...this.selectedRecords, externalRecord];
            this.searchKeyword = '';
            this.searchResults = [];
            this.showDropdown = false;
        }
        console.log('handleKeyDown:', JSON.stringify(this.selectedRecords));
        this.sendUpdatedData();
    }

    handleSelect(event) {
        debugger;
        const label = event.currentTarget.dataset.label;
        const id = event.currentTarget.dataset.id;

        const selectedRecord = this.searchResults.find(rec =>
            rec.Id === id || rec.Name === label || rec.Email === label
        );
        if (selectedRecord) {
            this.selectedRecords = [...this.selectedRecords, selectedRecord];
            this.searchKeyword = '';
            this.searchResults = [];
            this.showDropdown = false;
        }
        console.log('handleSelect:', JSON.stringify(this.selectedRecords));
        this.sendUpdatedData();
    }

    handleRemove(event) {
        debugger;
        const pillName = event.detail.name;
        this.selectedRecords = this.selectedRecords.filter(rec =>
            rec.Id !== pillName && rec.Email !== pillName
        );
        console.log('handleRemove ', JSON.stringify(this.selectedRecords));
        this.sendUpdatedData();
    }

    isValidEmail(email) {
        const regex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
        return regex.test(email);
    }

    get computedSelectedRecords() {
        return this.selectedRecords.map(record => {
            return {
                key: record.Id || record.Email,
                label: record.Name || record.Email,
                icon: record.isExternal ? 'utility:email' : 'standard:user'
            };
        });
    }

    get computedSearchResults() {
        return this.searchResults.map(record => {
            return {
                key: record.Id || record.Email,
                label: record.Name || record.Email
            };
        });
    }

    sendUpdatedData(){
        const event = new CustomEvent('selectionchange', {
            detail: this.selectedRecords
        });
        this.dispatchEvent(event);
    }

}