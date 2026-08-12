import { LightningElement,api,track } from 'lwc';
import getQuotesOnLoad from '@salesforce/apex/DmsPortal_Controller.getQuotesOnLoad';
import ValidateEstimate from '@salesforce/apex/DmsPortal_Controller.ValidateEstimate';
import createOrderWithSelectedQuoteLIneItems from '@salesforce/apex/DmsPortal_Controller.createOrderWithSelectedQuoteLIneItems';
import clearCart from '@salesforce/apex/DmsPortal_Controller.clearCart';





export default class DmsPortalOrderForProject extends LightningElement {
    @track _loggedAccount;
    @api loggedUser;
    @track quotes=[];
    @track projects=[];
    @track isLoading = false;
    @track showIntimatedSales=false;
    @track showProjectsScreen=false;
    @track searchText;
    @track currentQuote;
    @track filteredProjects=[];
    @track selectedProjectId;
    @track isDropdownOpen=false;
    @track numberItemsInCart=0;
    @track showClearCart=false;
    @track showProjectError=false;
    @track showNoQuantProducts = false;

    @api set loggedAccount(value) {
        this._loggedAccount = value;
        if(this._loggedAccount){
            this.getQuotesListOnLoad();
        }
    }
    get loggedAccount() {
        return this._loggedAccount;
    } 
    async getQuotesListOnLoad(){
        debugger;
        this.isLoading = true;
        try{
            let result = await getQuotesOnLoad({accId:this.loggedAccount.Id});
            if(result){
                this.projects=result.projectsList;
                this.numberItemsInCart=result.numberItemsInCart;
                this.quotes = result.quotesList.map(quote=>{
                    if(quote?.ExpirationDate!=null  && new Date(quote.ExpirationDate).toDateString() === new Date().toDateString() ||new Date(quote.ExpirationDate) > new Date()){
                        return {
                            ...quote,
                            isExpired:false,
                            styleClass:'notexpired',
                            shippingAddr : quote.ShippingAddress
                                    ? [
                                        quote.ShippingAddress.street,
                                        quote.ShippingAddress.city,
                                        quote.ShippingAddress.state,
                                        quote.ShippingAddress.postalCode,
                                        quote.ShippingAddress.country
                                    ]
                                        .filter(part => part)
                                        .join(', ')
                                    : '',
                            billingAddr:quote.BillingAddress
                                    ? [
                                        quote.BillingAddress.street,
                                        quote.BillingAddress.city,
                                        quote.BillingAddress.state,
                                        quote.BillingAddress.postalCode,
                                        quote.BillingAddress.country
                                    ]
                                        .filter(part => part)
                                        .join(', ')
                                    : '',
                        }
                    }
                    return {
                        ...quote,
                        isExpired:true,
                        styleClass:'expired',
                        shippingAddr : quote.ShippingAddress
                                    ? [
                                        quote.ShippingAddress.street,
                                        quote.ShippingAddress.city,
                                        quote.ShippingAddress.state,
                                        quote.ShippingAddress.postalCode,
                                        quote.ShippingAddress.country
                                    ]
                                        .filter(part => part)
                                        .join(', ')
                                    : '',
                        billingAddr:quote.BillingAddress
                                    ? [
                                        quote.BillingAddress.street,
                                        quote.BillingAddress.city,
                                        quote.BillingAddress.state,
                                        quote.BillingAddress.postalCode,
                                        quote.BillingAddress.country
                                    ]
                                        .filter(part => part)
                                        .join(', ')
                                    : '',
                    }
                });
            }
            this.isLoading=false;

        }catch(error){
            isLoading = false;
            console.error('Error While Fetching Quotes',error);
        }
    }
    handleIntimateSales(event){
        this.isLoading=true;
        debugger;
        const id=event.target.dataset.id;
        ValidateEstimate({ estimate: id, accId: this.loggedAccount.Id })
        .then(result=>{
            this.showIntimatedSales=true;
            this.isLoading=false;
        })
        .catch(error=>{
            this.showIntimatedSales=false;
            this.isLoading=false;
        });
    }
    handleIntimateSalesOk(){
        debugger;
        this.showIntimatedSales=false;
        this.showProjectsScreen=false;
    }
    handleAddToCart(event){
        debugger;
        const quoteId=event.target.dataset.id;
        const hasAvailQuantity = this.quotes.some(q=>q.Id==quoteId && q.Total_Remaining_Quantity__c>0);
        if(!hasAvailQuantity){
            this.showNoQuantProducts=true;
            return;
        }
        this.searchText='';
        if(quoteId){
            if(this.numberItemsInCart<=0){
                this.showProjectsScreen=true;
                this.currentQuote=this.quotes.find(q=>q.Id==quoteId);
            }else{
                this.showClearCart=true;
                this.currentQuote=this.quotes.find(q=>q.Id==quoteId);
            }
        }
    }
    handleSearch(event) {
        debugger;
        this.searchText = event.target.value.toLowerCase();
        this.showProjectError=false;
        if (this.searchText) {
            this.filteredProjects =this.projects.filter(proj =>
                proj.Name.toLowerCase().includes(this.searchText)
            );
        } else {
        this.filteredProjects = this.projects;
        }
        this.isDropdownOpen = true;
    }
    handleSelectProject(event) {
        debugger
        this.showProjectError=false;
        const selectedId = event.target.dataset.value;
        this.selectedProjectId = selectedId;
        this.searchText=event.target.textContent;
        // this.showProjectError = false;
        this.filteredProjects = [];
    }
    handleSave(){
        debugger;
        this.isLoading=true;
        if(this.selectedProjectId==null || this.selectedProjectId==''){
            this.isLoading=false;
            this.showProjectError=true;
            return ;
        }
        this.showProjectError=false;
        createOrderWithSelectedQuoteLIneItems({accId:this.loggedAccount.Id,quoteId:this.currentQuote.Id,projectId:this.selectedProjectId})
        .then(result=>{
            this.showProjectsScreen=false;
            this.getQuotesListOnLoad();
            this.openComponent();
            this.isLoading=false;
        })
        .catch(error=>{
            console.error('Error while creating the order with Quote line items');
            this.isLoading=false;
        })
    }
    clearCart() {
        debugger;
        this.isLoading = true;
        clearCart({accId : this.loggedAccount.Id})
            .then(result => {
                if(result == 'Success') {
                    this.numberItemsInCart = 0;
                    this.showClearCart = false;
                    this.showProjectsScreen=true;
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.log('Error while clearing cart ---> ' + JSON.stringify(error));
                this.isLoading = false;
            });
    }
    openComponent(event) {
        debugger;
        const compName = 'shoppingCart';
        this.dispatchEvent(new CustomEvent('opencomponent', {
            detail: {
                component: compName
            }
        }));
    }
    handleNoQuantProductsOk(){
        this.showNoQuantProducts = false;
    }
}