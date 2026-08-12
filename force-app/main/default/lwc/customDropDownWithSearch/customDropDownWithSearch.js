import { LightningElement, track,wire } from 'lwc';
import getAccounts from '@salesforce/apex/NavigateToNewOppController.getAllProjects';

export default class AccountDropdownSearch extends LightningElement {
    accounts = [];
    filteredAccounts = [];
    searchText = '';

    @wire(getAccounts)
    wiredAccounts({data, error}) {
        if (data) {
            this.accounts = data;
            this.filteredAccounts = data;
        }
    }

    handleSearch(event) {
        this.searchText = event.target.value.toLowerCase();
        this.filteredAccounts = this.accounts.filter(acc =>
            acc.Name.toLowerCase().includes(this.searchText)
        );
    }

    handleSelect(event) {
        const selectedId = event.target.dataset.id;
        // Handle selected account here
    }
}