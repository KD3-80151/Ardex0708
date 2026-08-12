import { api, LightningElement,track } from 'lwc';
import getInvoices from '@salesforce/apex/DmsPortal_Controller.getInvoices';

export default class DmsPortalCreditLine extends LightningElement {
    @track transactions = [];
    @track paginatedData = [];
    @track creditLimit=0;
    @track availableLimit=0;
    @track _loggedAccount;
    @track _loggedUser;
    @track hasTransactions=true;
    @track isLoading = false;
    @track endDate='28-Aug-2025';
    @track startDate='20-Jun-2025';
    @api
    get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value){
        this._loggedAccount = value;
        this.formatData();
    }
    @api 
    get loggedUser() {
        return this._loggedUser;
    }
    set loggedUser(value) {
        this._loggedUser = value;
        this.formatData();
    }

    formatData() {
        if(this.loggedAccount && this.loggedUser) {
            this.creditLimit = this.loggedAccount.Credit_Limit__c != null ? new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(this.loggedAccount.Credit_Limit__c) : new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(0);
            this.availableLimitvalue = this.loggedAccount.Available_Limit__c ? new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(this.loggedAccount.Available_Limit__c) : new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(0);
            this.getTransactions(this.loggedAccount);
        }
    }
    
    getTransactions(account){
        debugger;
        this.isLoading = true;
        getInvoices({accountId:account.Id})
        .then(result=>{
            this.transactions=result
            .filter(transaction=>transaction.Payment_method__c=='Credit Line')
            .map((transaction,index)=>{
                    return {
                    ...transaction,
                    sNo:index+1,
                    statusClass:'status-'+transaction.Status__c,
                    amt: transaction.Amount__c ? new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(transaction.Amount__c) : new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(0),
                    date:new Date(transaction.Inv_Date__c).toLocaleDateString('en-GB', { year: 'numeric', month: 'short', day: '2-digit' }).replaceAll(' ', '-')
                }
            })
            if(this.transactions.length==0){
                this.hasTransactions=false;
            }
            this.isLoading = false;
        })
        .catch(error=>{
            console.log(error);
            this.isLoading = false;
        })
    }

    handlePagination(event) {
        this.paginatedData = event.detail.recordToDisplay;
    }
}