import { LightningElement,api,wire,track } from 'lwc';
import getInvoices from '@salesforce/apex/DmsPortal_Controller.getInvoices';

export default class DmsPortalPaymentHistory extends LightningElement {
    _loggedAccount;
    @api
    set loggedAccount(value){
        this._loggedAccount=value;
        this.getTransactions(this._loggedAccount);
    }
    get loggedAccount(){
        return this._loggedAccount;
    }
    @track paginatedData = [];
    @track transactions =null;
    @track error;
    @track isLoading = false;

    get hasTransactions() {
    return this.transactions && this.transactions.length > 0;
}


    getTransactions(value){
        const accId=value.Id;
        this.isLoading = true;
        getInvoices({accountId:accId})
        .then(result=>{
            this.transactions=result.map((transaction,index)=>({
                ...transaction,
                sNo:index+1,
                statusClass:'status-'+transaction.Status__c,
                date:new Date(transaction.Inv_Date__c).toLocaleDateString('en-GB', { year: 'numeric', month: 'short', day: '2-digit' }).replaceAll(' ', '-')
            }))
            this.isLoading = false;
        })
        .catch(error=>{
            this.error=error;
            this.isLoading = false;
        })
    }
    handlePagination(event) {
        this.paginatedData = event.detail.recordToDisplay;
    }
}