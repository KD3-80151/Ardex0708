import { LightningElement,wire,track,api } from 'lwc';
import getProductsOrdersList from '@salesforce/apex/ProductsOrdersController.getProductsOrdersList';
import getOrdersOnLoad from '@salesforce/apex/DmsPortal_Controller.getOrdersOnLoad';
import getDraftOrderProductsWithQuantity from '@salesforce/apex/DmsPortal_Controller.getDraftOrderProductsWithQuantity';
import pdtImg from '@salesforce/label/c.Universal_Product_Image';
import addToCart from '@salesforce/apex/DmsPortal_Controller.addToCart';
import getShoppingCartOnLoadData from '@salesforce/apex/DmsPortal_Controller.getShoppingCartOnLoadData';
import ValidateEstimate from '@salesforce/apex/DmsPortal_Controller.ValidateEstimate';
import checkEstimateValidation from '@salesforce/apex/DmsPortal_Controller.checkEstimateValidation';
import getAddressessOf05and22 from '@salesforce/apex/DmsPortal_Controller.getAddressessOf05and22';
import getPricesOfProducts from '@salesforce/apex/DmsPortal_Controller.getPricesOfProducts';
import saveDivisionalCodeOnSalesIndent from '@salesforce/apex/DmsPortal_Controller.saveDivisionalCodeOnSalesIndent';
import clearCart from '@salesforce/apex/DmsPortal_Controller.clearCart';

export default class DmsPortalSearchResult extends LightningElement {
    @track _products;
    @track _productXimageUrl;
    @api orders;
    @track error=null;
    @track _searchTerm;
    @track _loggedAccount;
    @track accountId='001fs0000003YjWAAU';
    @track filteredProducts =[];
    @track filteredOrders;
    @track filteredProductsCount=false;;
    @track filteredOrdersCount=false;
    @track currentOrderToView;
    @track showViewDetailsDashboard=false;
    @track showSidePanel = false;
    @track orderDetails;
    @track _loggedUser;
    @track statusSteps;
    @track cancellationReason;
    @track executedraftOrders=true;
    @track selectedProduct = {};
    @track divisioncodes = [];
    @track show0522MOdal = false;
    @track addNewAddrComp = false;
    @track hasQuote = false;
    @track endUser = '';
    @track numberItemsInCart = 0;
    @track userEstimate = '';
    @track is07Or08Code = false;
    @track requireEstimateMsg = false;
    @track showIntimateSales = false;
    @track show0708AddressModal = false;
    @track showselectedDivisionCode = '-';
    @track estimateListPriceList;
    @track orderShipAddress;
    @track addresses = [];
    @track formattedAddresses = [];
    @track selectedAddr;
    @track addressesOf0708 = [];
    @track formattedAddressesOf0708 = [];
    @track estimateLineItems = [];
    @track selected0708address;
    @track showProvisionCodesModal = false;
    @track showProvisionCodesModalParent = false;
    @track showErrorModal = false;
    @track showDecisionModal = false;
    @track showSuccessModal = false;
    @track allProds = [];
    @track productFamily='';   
    @track familyOptions = [];
    @track hasDiffFamily = false;
    @track showSelectFamily = false;
    @track hasQuote=false;
    @track showClearCart = false;

    @track _accId;
    @api get accId(){
        return this._accId;
    }
    set accId(value){
        this._accId = value;
    }
    @api
    set loggedAccount(value) {
        debugger
        this._loggedAccount = value;
        this.getOnLoadData();
        // this.getDraftOrderProductsOnLoad();

    }
    get loggedAccount() {
        return this._loggedAccount;
    }
    @api 
    set loggedUser(value) {
        debugger
        this._loggedUser = value;
        this.getOnLoadData();

    }
    get loggedUser() {
        return this._loggedUser;
    }

    @api 
    set searchTerm(value) {
        debugger
        this._searchTerm = value;
        this.productForAddToCart = this.filteredProducts.filter((product) => product.quantity > 0);
        if(this.productForAddToCart.length > 0 && (this._searchTerm=='' || this._searchTerm.length<=0)){
            this.showDecisionModal = true;
            return;
        }else if(this._searchTerm=='' || this._searchTerm.length<=0){
            this.dispatchEvent(new CustomEvent('closesearch', {detail: {closeSearch: true}}))
            return;
        }
       this.handleSearchTermChange(this._searchTerm);
    }
    get searchTerm() {        
        return this._searchTerm;
    }
    @api
    set products(value) {
        debugger;
        this._products = value;
        this.allProds = this._products.map(prod=>{
            return {
                ...prod,
                quantity:0
            }
        });
        // this.getDraftOrderProductsOnLoad();
        this.handleSearchTermChange(this._searchTerm);
    }
    get products() {
        return this._products;
    }
    @api
    set productXimageUrl(value) {
        debugger;
        this._productXimageUrl = value;
         this.allProds=this.allProds.map(prod=>({
            ...prod,
            image: (this.productXimageUrl[prod.Id]?.[0]) ? this.productXimageUrl[prod.Id]?.[0]: '/sfc/servlet.shepherd/version/download/' + pdtImg
 
        }))
        this.getOnLoadData();
        
    }
    get productXimageUrl() {
        return this._productXimageUrl;
    }
     
     statusColorMap={
         'Order Placed':'#3db2c2',
         'Order Shipped':'#5BC0EB',
         'Order Out For Delivery':'#f8c265ff',
         'Order Delivered':'#7DC37D',
         'Order Cancelled':'#ff8f66',
         'Submitted':'#9b4e93ff',
     };
     get hasDivisionCode(){
        return this.showselectedDivisionCode!='-' && this.showselectedDivisionCode!=null && this.showselectedDivisionCode!='';
     }
     get hasproductFamily(){
        return this.productFamily!='-' && this.productFamily!=null && this.productFamily!='';
     }
    handleCloseModal(){
        this.showErrorModal = false;
        this.showSuccessModal = false;
    }
    // @wire(getProductsOrdersList,{accountId:'$accountId'})
    // wiredgetProduct({data,error}){
    //     debugger
    //     console.log('this.recordId==>'+this.accountId);
        
    //       if(data){
    //         console.log('ordersList====>',data.ordsList);
    //         console.log('productsList====>',data.prodsList);
    //         this.orders=data.ordsList;
    //         this.products=data.prodsList;
    //         this.error=null;
    //         this.handleSearchTermChange(this._searchTerm);

 
    //       }else if(error){
    //           this.orders=null;
    //           this.products=null;
    //           this.error=error;
    //           console.log('error occured==========>',error);
    //       }
    // }
     getOnLoadData() {
            debugger;
            if( this.productXimageUrl && this.loggedAccount) {
                getOrdersOnLoad({acc: this.loggedAccount })
                .then(result => {
                    if (result) {
                        this.orders = result.orders.map(order => {
                            const newOrder = { ...order };
                            newOrder.OrderItems = order.OrderItems.map(item => {
                                return {
                                    ...item,
                                    imageUrl: (this.productXimageUrl[item.Product2Id]?.[0]) ? this.productXimageUrl[item.Product2Id]?.[0] : '/sfc/servlet.shepherd/version/download/' + pdtImg
                                }
                            });
                            newOrder.editable = order.Order_Status_External__c == 'Order Placed';
                            newOrder.shippingAddress = order.ShippingAddress
                                ? Object.values(order.ShippingAddress).filter(val => !!val).join(', ')
                                : '';
                            newOrder.TotalAmount = new Intl.NumberFormat('en-US', {
                                                        style: 'currency',
                                                        currency: this.loggedUser.DefaultCurrencyIsoCode
                                                    }).format(order.Total_Amount__c);
                            newOrder.statusBgColor =`background-color: ${this.statusColorMap[order.Order_Status_External__c]}`
                           
                            return newOrder;
                        });
                        this.statusSteps = Object.keys(result.trackStatus).map(key => ({
                            label: result.trackStatus[key]
                        }));
                        this.cancellationReason = Object.entries(result.cancellationReason).map(([key, value]) => ({ key, value }));
                        this.orders =[...this.orders];
                        this.filteredOrders=this.orders ? this.orders.filter(order=>order?.OrderNumber.includes(this.searchTerm)) : [];
                        this.filteredOrders=this.filteredOrders.map((order,index)=>({
                            ...order,
                            sNo:index+1}))
                                        // this.getDraftOrderProductsOnLoad();
                        this.getListPricesOfProducts();
                        

                    }
                })
                .catch(error => {
                    console.error(error);
                })
            } else{
                console.log('Orders not loaded yet!');
            }
        }
    getDraftOrderProductsOnLoad(){
       debugger;
       if(this.loggedAccount && this.allProds && this.executedraftOrders){
        // getDraftOrderProductsWithQuantity({account:this.loggedAccount})
        // .then(result=>{
        //     if(result){
        //         const productQuantity=result;
                this.allProds=this.allProds.map(product=>({
                    ...product,
                    quantity:0
                }))
            // }
            this.executedraftOrders=false;
        // })
        // .catch(error=>{
        //     console.error(error);
        // })
       }
       else{
           console.log('Products not loaded yet!');
       }
    }

    async handleSearchTermChange(value){
        debugger;
        this.getOnLoadData();
        // this.getDraftOrderProductsOnLoad();
          this.filteredOrders=this.orders ? this.orders.filter(order=>order?.OrderNumber.includes(value)) : [];
          this.filteredOrders=this.filteredOrders.map((order,index)=>({
            ...order,
            sNo:index+1}))

          this.filteredProducts=this.allProds ? this.allProds.filter(product=>(product?.Name.toLowerCase()).includes(value.toLowerCase())) : [];
          this.filteredProducts=this.filteredProducts.map((product,index)=>({
            ...product,
            sNo:index+1}))
            if(this.filteredProducts.length>0){
                this.filteredProductsCount=true;
            }else {
                this.filteredProductsCount=false;
            }
            if(this.filteredOrders.length>0){
                this.filteredOrdersCount=true;
            }else {
                this.filteredOrdersCount=false;
            }
   

    }
    handleMinus(event){
        debugger;
        const currProduct=event.target.dataset.id;
         this.allProds=this.allProds.map((product)=>{
            if(currProduct==product.Id){
                if(product.quantity>1){                   
                    product.quantity=product.quantity-1;
                }
                else{
                  product.quantity=product.quantity;  
                }
            }
            return product;
        })
        this.updateQuantity();
    }
    handleQuantityChange(event){
        debugger;
        const currProduct=event.target.dataset.id;
        const currQuantity=event.target.value;
        this.allProds=this.allProds.map((product)=>{
            if(currProduct==product.Id){
                if(currQuantity>0){
                    product.quantity=currQuantity;
                }
                else{
                    product.quantity=product.quantity;
                    event.target.value = product.quantity;
                }
            }
            return product;
        })
        this.updateQuantity();
    }
    handlePlus(event){
        debugger;
        const currProduct=event.target.dataset.id;
         this.allProds=this.allProds.map((product)=>{
            if(currProduct==product.Id){
                    product.quantity=product.quantity+1;
            }
            return product;
        })
       this.updateQuantity();
        this.allProds = [...this.allProds]; // Force reactivity
        this.filteredProducts = [...this.filteredProducts]; // Force re-render

    }
    updateQuantity(){
        debugger;
        this.filteredProducts=this.allProds ? this.allProds.filter(product=>(product?.Name.toLowerCase()).includes(this.searchTerm.toLowerCase())) : [];
        this.filteredProducts=this.filteredProducts.map((product,index)=>({
        ...product,
        sNo:index+1}))
        if(this.filteredProducts.length>0){
            this.filteredProductsCount=true;
        }else {
            this.filteredProductsCount=false;
        }
    }
    clearCart() {
        debugger;
        this.isLoading = true;
        clearCart({accId : this.loggedAccount.Id})
            .then(result => {
                if(result == 'Success') {
                    
                    this.hasQuote =false;
                    // this.endUser = '';
                    // this.numberItemsInCart = 0;
                    this.showClearCart = false;
                    this.showProvisionCodesModalParent = true;
                    this.showErrorModal = false;
                    // this.handleAddToCart1();
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.log('Error while clearing cart ---> ' + JSON.stringify(error));
                this.isLoading = false;
            });
    }
    clearCart2() {
            debugger;
            this.isLoading = true;
            clearCart({accId : this.loggedAccount.Id})
                .then(result => {
                    if(result == 'Success') {
                        this.hasQuote =false;
                        this.endUser = '';
                        this.numberItemsInCart = 0;
                        this.showClearCart = false;
                        this.showProvisionCodesModalParent = true;
                        this.showErrorModal = false;
                        this.getListPricesOfProducts();
                        // this.handleAddToCart1();
                    }
                    this.isLoading = false;
                })
                .catch(error => {
                    console.log('Error while clearing cart ---> ' + JSON.stringify(error));
                    this.isLoading = false;
                });
        }
    showDetails(event) {
        this.selectedProductId = event.target.dataset.id;
        this.selectedProduct = this.allProds.find(product => product.Id === this.selectedProductId);
        this.showSidePanel = true;
    }

    closeSidePanel() {
        debugger;
        this.showSidePanel = false;
        this.showViewDetailsDashboard=false;
    }

    hideSidePanel(event) {
        debugger;
        this.showSidePanel = event.detail;
    }

    hanldeViewDetails(event){
        debugger;
         this.getOnLoadData();
         this.currentOrderToView=event.target.dataset.id;
         this.showViewDetailsDashboard=true;
         this.orderDetails=this.orders.filter(order=>order.Id==this.currentOrderToView)[0];
         console.log('orderDetails==>',this.orderDetails);
         

    }
    // hideSidePanel(){
    //     this.showViewDetailsDashboard=false;
    // }
    handleCancelEvent(){
        this.showViewDetailsDashboard=false;
    }
    //new code for add to cart functionality

    handleAddressNext() {
        debugger;
        // if(this.selectedProjectId == null || this.selectedProjectId == '') {
        //     this.showProjectError = true;
        //     return;
        // }
        if(!this.hasproductFamily && this.filterdFamily!='none' && this.filterdFamily.length<=0){
            this.showSelectFamily = true;
            return;
        }
        if(this.hasDiffFamily){
            return;
        }
        this.show0522MOdal = false;
        this.orderShipAddress = this.selectedAddr;
        this.handleAddToCart();

    }
    handleaddressBack() {
        this.show0522MOdal = false;
        this.showProvisionCodesModal = true;
    }
    @track selectedDivisionCode = '-';
    handleDivisionCodeChange(event) {
        debugger;
        this.selectedDivisionCode = event.target.value;
        this.divisioncodes = this.divisioncodes.map(item => {
            return {
                ...item,
                selected: item.value === this.selectedDivisionCode
            };
        });
        this.getAddressForDiCodes();
    }
    handleAddToCart1(event) {
            debugger;
            this.showDecisionModal = false;            
            this.productForAddToCart = this.filteredProducts.filter((product) => product.quantity > 0);
            if (this.productForAddToCart.length > 0) {
                // this.divisioncodes = this.loggedAccount?.Division_Code__c.split(';').map((item, index) => {
                //     return {
                //         value: item,
                //         selected: false
                //     };
                // });
                // if(this.divisioncodes[0].value=='07' || this.divisioncodes[0].value=='08'){
                //    this.is07Or08Code=true;
                // }
                if(!(this.loggedAccount?.Division_Code__c.includes('05')) && !(this.loggedAccount?.Division_Code__c.includes('22'))){
                    this.show05NotExistance=true;
                    return;
                }
                if(this.loggedAccount?.Division_Code__c.includes('05')){
                    debugger;
                    this.divisioncodes.push({label:'Retail',value:'05',selected: false});
                }
                if(this.loggedAccount?.Division_Code__c.includes('22')){
                    debugger;
                    this.divisioncodes.push({label:'Wholesale',value:'22',selected: false});
                }
                this.showProvisionCodesModal = this.showProvisionCodesModalParent;
                this.showProvisionCodesModal = this.hasproductFamily==false?true:this.showProvisionCodesModal;
                this.is07Or08Code = false;
                this.productForAddToCart = this.productForAddToCart.map(pdt => {
                    return {
                        Id: pdt.Id,
                        Quantity: parseFloat(pdt.quantity).toFixed(2),
                        unitPrice: pdt.sortPrice
                    }
                });
                if (this.showProvisionCodesModalParent == false && this.hasproductFamily) {
                    debugger
                    this.handleAddToCart();
                }
            } else {
                this.showErrorModal = true;
                return;
            }
            if((this.endUser || this.numberItemsInCart > 0) && this.endUser != this.accId) {
                this.showClearCart = true;
                return;
            }
    }
    async getListPricesOfProducts() {
        debugger
        // this.isLoading = true;
        try {
            const result = await getPricesOfProducts({
                accId: this.loggedAccount.Id,
                loggedUser: this.loggedUser
            });
    
            if (result.priceMap) {
                const estimateListPriceList = result.priceMap;
    
                const formatPrice = (listPrice) =>
                    new Intl.NumberFormat('en-US', {
                        style: 'currency',
                        currency: this.loggedUser.DefaultCurrencyIsoCode
                    }).format(listPrice || 0);
    
                this.allProds = this.allProds.map(prod => ({
                    ...prod,
                    sortPrice: estimateListPriceList[prod.Id],
                    formattedListPrice: formatPrice(estimateListPriceList[prod.Id]),
                    quantity:prod.quantity
                }));
                this.filteredProducts = this.filteredProducts.map(prod => ({
                    ...prod,
                    sortPrice: estimateListPriceList[prod.Id],
                    formattedListPrice: formatPrice(estimateListPriceList[prod.Id]),
                    quantity:prod.quantity
                }));
                this.filteredProducts = this.filteredProducts.map(prod => ({
                    ...prod,
                    sortPrice: estimateListPriceList[prod.Id],
                    formattedListPrice: formatPrice(estimateListPriceList[prod.Id]),                    
                    stockBadgeClass: 'badge bg-' + prod.stockClass,
                    // stock: this.productIdXquantity[prod.Id],
                    quantity:prod.quantity
                }));
                
            }
            debugger
            if (result.divisionCodeExist !== '-') {
                this.showProvisionCodesModalParent = false;
                this.selectedDivisionCode = '-';
                this.userEstimate = '';
                this.showselectedDivisionCode = result.divisionCodeExist;
            } else {
                this.showProvisionCodesModalParent = true;
                this.showselectedDivisionCode = result.divisionCodeExist;
            }
            if(result.productFamily){
                this.productFamily = result.productFamily;

            }
            if(this.hasproductFamily){

                this.allProds = this.allProds.filter(product=>product.Family==this.productFamily);
                this.updateQuantity();
            }
            this.familyOptions = [
                { label: "--None--", value: "none" },
                ...Object.keys(result.prodFamilyPickValues).map(picklistval => ({
                    label: picklistval,
                    value: result.prodFamilyPickValues[picklistval]
                }))
            ];
            this.hasQuote = result.quoteId!=null;
            this.endUser = result.endUserId;
            this.numberItemsInCart = result.numberItemsInCart;  
             if((this.endUser || this.numberItemsInCart > 0) && this.endUser != this.accId) {
                this.showClearCart = true;
                return;
            }  
        } catch (error) {
            console.error('Error while getting list prices of products ---> ', JSON.stringify(error));
        } finally {
            this.isLoading = false;
        }
    }
    getAddressForDiCodes() {
        debugger;
        // this.isLoading = true;
        if (this.loggedAccount) {
            getAddressessOf05and22({ accId: this.loggedAccount.Id })
                .then(result => {
                    let allRawAddresses = [];
                    let allFormattedAddresses = [];
                    let index = 0;
                    for (let source in result.addressessMap) {
                        if(source == 'Account Billing') {
                            this.billAddrs = result.addressessMap[source][0];
                            continue;
                        }
                        if(source != 'Account Billing' || source != 'Estimate Shipping' || source != 'Estimate Billing') {
                            let addrList = result.addressessMap[source];

                            addrList.forEach(addr => {
                                // raw address object
                                allRawAddresses.push({
                                    id: index,
                                    address: addr,
                                    source: source
                                });

                                // formatted string
                                let formattedShipAddr = addr
                                    ? [
                                        addr.street,
                                        addr.city,
                                        addr.state,
                                        addr.postalCode,
                                        addr.country
                                    ]
                                        .filter(part => part)
                                        .join(', ')
                                    : '';

                                allFormattedAddresses.push({
                                    id: index,
                                    address: formattedShipAddr,
                                    source: source,
                                    selected: index === 0 // first one default selected
                                });

                                // set default selected
                                if (index === 0) {
                                    this.selectedAddr = {
                                        id: index,
                                        address: addr,
                                        source: source,
                                        selected: true
                                    };
                                }

                                index++;
                            });
                        }
                    }
                    // assign to tracked vars
                    this.addresses = allRawAddresses;
                    this.formattedAddresses = allFormattedAddresses.filter(
                        (obj, index, self) => index === self.findIndex(o => o.address === obj.address)
                    );
                    this.show0522MOdal = true;

                    console.log('Raw Addresses => ', JSON.stringify(this.addressesOf0708));
                    console.log('Formatted Addresses => ', JSON.stringify(this.formattedAddressesOf0708));
                    console.log('Selected Address => ', JSON.stringify(this.selected0708address));
                    this.isLoading = false;
                }).catch(error => {
                    this.isLoading = false;
                    console.log('Error while validating estimate ---> ' + JSON.stringify(error));
                })
        }
    }
    handleAddrSelect(event) {
        debugger
        const selectedAddrId = event.target.dataset.id;
        this.formattedAddresses = this.formattedAddresses.map(addr => ({
            ...addr,
            selected: addr.id == selectedAddrId
        }));
        this.selectedAddr = this.addresses.find(addr => addr.id == selectedAddrId);
    }
    openAddNewAddrComp() {
        debugger;
        this.show0522MOdal = false;
        this.showProvisionCodesModal = false;
        this.show0708AddressModal = false;
        this.addNewAddrComp = true;
    }
    saveDivisionalCodeOnOrder() {
        debugger;
        this.isLoading = true;
        saveDivisionalCodeOnSalesIndent({ accId: this.loggedAccount.Id, divisionCode: this.showselectedDivisionCode, estimate: this.userEstimate })
        .then(result => {
            this.isLoading = false;
            console.log('result', result);
        }).catch(error => {
            console.log('Error while adding to cart ---> ' + JSON.stringify(error));
            this.isLoading = false;
        })
    }
    handleCodeNext() {
        debugger;
        if(this.selectedProjectId == '' || this.selectedProjectId == null){
            this.showProjectError = true;
            return;
        }
        // if(this.selectedDivisionCode=='__'){
        //     this.showProvisionCodesModal=false; 
        // }              
        if (this.selectedDivisionCode == '05' || this.selectedDivisionCode == '22') {
            // if(this.selectedDivisionCode=='__'){
            // this.selectedDivisionCode=this.divisioncodes[0].value;
            this.showselectedDivisionCode = this.selectedDivisionCode;
            // this.showProvisionCodesModal=false;
            // }
            this.show0522MOdal = true;
        }
        else if (this.selectedDivisionCode == '07' || this.selectedDivisionCode == '08') {
            // if(this.selectedDivisionCode=='__'){
            //     this.selectedDivisionCode=this.divisioncodes[0].value;
            if (this.userEstimate == '') {
                this.requireEstimateMsg = true;
                return;
            }
            this.requireEstimateMsg = false;
            // this.showProvisionCodesModal=false;
            // }
            
            if (this.userEstimate == '') {
                this.requireEstimateMsg = true;
                return;
            }
            this.showselectedDivisionCode = this.selectedDivisionCode;
            this.ValidateUserEstimate();
        }
    }
    handleAddToCart() {
        debugger;
        // if(this.tileView) {
        //     const itemId = event.target.dataset.id;
        //     this.productForAddToCart = this.productsToDisplay.filter((product) => product.Id == itemId && product.quantity > 0);
        // } else if(this.listView) {
        //     this.productForAddToCart = this.productsToDisplay.filter((product) => product.selected == true && product.quantity > 0);
        // }
        // if(this.productForAddToCart.length > 0) {
        //     this.productForAddToCart = this.productForAddToCart.map(pdt => {
        //         return{
        //             Id: pdt.Id,
        //             Quantity: parseFloat(pdt.quantity).toFixed(2)
        //         }
        //     });
        this.isLoading = true;
        if (this.showProvisionCodesModalParent == false) {
            this.orderShipAddress = null;
            this.selectedDivisionCode = '-';
            this.userEstimate = '';
        }
        if (this.estimateLineItems.length > 0) {
            if (!this.productForAddToCart) {
                this.productForAddToCart = [];
            }

            this.estimateLineItems.forEach(item => {
                const existing = this.productForAddToCart.find(p => p.Id === item.Product2Id);
                const qty = Number(item.Quantity) || 0;
                const price = Number(item.UnitPrice) || 0;

                if (existing) {
                    existing.Quantity = Number(existing.Quantity) + qty;
                    existing.unitprice = price; // update with new price
                } else {
                    this.productForAddToCart.push({
                        Id: item.Product2Id,
                        Quantity: qty,
                        unitprice: price
                    });
                }
            });
        }
        if(this.hasQuote){
            this.showhasQuote=true;
        }

        if((this.endUser || this.numberItemsInCart > 0) && this.endUser != this.accId) {
            this.showClearCart = true;
            return;
        }
        addToCart({ acc: this.loggedAccount, productList: this.productForAddToCart, user: this.loggedUser, billAddrs: this.billAddrs, shipAddrs: this.orderShipAddress, divisionCode: this.selectedDivisionCode, estimate: this.userEstimate, endUser: this.accId, projectId: this.selectedProjectId,productFamily:this.filterdFamily })
            .then(result => {
                if (result == 'Success') {
                    this.allProds.forEach((product) => {
                        product.quantity = 0;
                        product.selected = false;
                    });
                    this.showProvisionCodesModal = false;
                    this.productForAddToCart = [];
                    this.showSuccessModal = true;
                }
                this.isLoading = false;
                this.showselectedDivisionCode = this.selectedDivisionCode;
                // this.productsToDisplay = this.productsToDisplay.map(prod => {
                //     let listPrice = this.estimateListPriceList[prod.Id];

                //     return {
                //         ...prod,
                //         formattedListPrice: listPrice 
                //             ? new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' }).format(listPrice)
                //             : null
                // };
                // });
                // this.saveDivisionalCodeOnOrder();
                this.getListPricesOfProducts();

                
                

                if(this.searchTerm.length<=0){
                    this.dispatchEvent(new CustomEvent('closesearch', {detail: {closeSearch: true}}));
                }
                // this.allProds =this.allProds.filter(product=>product.Family==this.productFamily);
                // this.allProds = this.allProds.map((product=>({...product,quantity:0})))
                // this.filteredProducts=this.allProds ? this.allProds.filter(product=>(product?.Name.toLowerCase()).includes(this.searchTerm.toLowerCase())) : [];

            })
            .catch(error => {
                console.log('Error while adding to cart ---> ' + JSON.stringify(error));
                this.isLoading = false;
            })
        // }else {
        //     this.showErrorModal = true;
        // }
    }
    handleDismiss(){
        debugger;
        this.showDecisionModal = false;
        this.dispatchEvent(new CustomEvent('closesearch', {detail: {closeSearch: true}}));
    }
    handleChange(event){
        debugger;
        const selectedValue = event.target.value;
        this.showSelectFamily = false;
        this.filterdFamily = selectedValue;
        this.hasDiffFamily = this.allProds.some(prod => prod.quantity>0 && prod.Family != selectedValue);        
    }
    closeProvisionCodesModal() {
        debugger
        this.show0522MOdal = false;
        this.show0708AddressModal = false;
        this.showIntimateToOWner = false;
        this.requireEstimateMsg = false;
        this.showIntimateSales = false;
        this.userEstimate = '';
        this.is07Or08Code = false;
        this.showProvisionCodesModal = false;
        this.showselectedDivisionCode = '-';
        this.divisioncodes = [];
        this.hasDiffFamily = false;
    }
    openComponent(event) {
        debugger;
        const compName = event.currentTarget.getAttribute('data-id');
        this.dispatchEvent(new CustomEvent('opencomponentcart', {
            detail: {
                component: compName
            }
        }));
    }
    hideSidePanel2(event) {
        debugger;
        this.addNewAddrComp = false;
        this.showSidePanel = event.detail;
        // if (this.selectedDivisionCode == '05' || this.selectedDivisionCode == '22') {
            // this.showProvisionCodesModal=false;
            this.getAddressForDiCodes();
            this.show0522MOdal = true;
        // }
        // else if (this.selectedDivisionCode == '07' || this.selectedDivisionCode == '08') {
        //     this.intimateOwner();
        //     this.show0708AddressModal = true;
        // }
        this.showProvisionCodesModal = true;
    }
}