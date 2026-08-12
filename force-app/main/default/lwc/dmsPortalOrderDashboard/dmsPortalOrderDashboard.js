import { LightningElement, track, api, wire } from 'lwc';
import cancelOrder from '@salesforce/resourceUrl/cancelOrder';
import cancelSelectedOrder from '@salesforce/apex/DmsPortal_Controller.cancelOrder';
import getOrdersOnLoad from '@salesforce/apex/DmsPortal_Controller.getOrdersOnLoad';
import createReturn from '@salesforce/apex/DmsPortal_Controller.createReturn';
import reOrder from '@salesforce/apex/DmsPortal_Controller.addToCart';
import editOrder from '@salesforce/apex/DmsPortal_Controller.editOrder'; 
import issueListString from '@salesforce/label/c.Return_Issues_Values';
import pdtImg from '@salesforce/label/c.Universal_Product_Image'

export default class DMS_OrderDashboard extends LightningElement {
    cancelOrder = cancelOrder;
    @api get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value) {
        this._loggedAccount = value;
        this.getOnLoadData();
    }
    @api get loggedUser() {
        return this._loggedUser;
    }
    set loggedUser(value) {
        this._loggedUser = value;
        this.getOnLoadData();
    }
    @api get productXimageUrl() {
        return this.productXimage;
    }
    set productXimageUrl(value) {
        this.productXimage = value;
        this.getOnLoadData();
    }
    @track issueListString = issueListString;
    @track issueList = [];
    @track track = false;
    @track isLoading = false;
    @track completeDetail = false;
    @track cancelledDetail = false;
    @track showSidePanel = false;
    @track isDesktop = true;
    @track quoteExpiryModal = false;
    @track activeTab = 'upcoming';
    @track showCancelOrderPopup = false;
    @track tileView = false;
    @track listView = true;
    @track cancellationReasonScreen = false;
    @track showCancelSuccess = false;
    @track showReturnSuccess = false;
    @track showReturnModal = false;
    @track showEditOrderModal = false;
    @track showSuccessModal = false;
    @track orders = [];
    @track upcomingOrders = [];
    @track pendingOrders = [];
    @track cancelledOrders = [];
    @track completedOrders = [];
    @track statusSteps = [];
    @track cancellationReason = [];
    @track cancellationReasonSelected = [];
    @track estimateList = [];
    @track QutlineItemsToDisplay = [];
    @track currQlis = [];
    @track orderDetails = {};
    @track selectedIssue = '';
    @track allZeroError = '';
    @track draftOrder = {};
    @track showMisMatchError = false;
    @track showQuoteLineItems = false;
    @track showNoAvailQuanty = false;
    @track showProceedButton = true;
    @track quoteNumber='';

    connectedCallback() {
        if(window.innerWidth <= 768) {
            this.tileView = true;
            this.listView = false;
        } else {
            this.listView = true;
            this.tileView = false;
        }
    }
    
    get hasUpcomingOrders() {
        return this.upcomingOrders && this.upcomingOrders.length > 0;
    }

    // get hasPendingOrders() {
    //     return this.pendingOrders && this.pendingOrders.length > 0;
    // }

    get hasCompletedOrders() {
        return this.completedOrders && this.completedOrders.length > 0;
    }

    get hasCancelledOrders() {
        return this.cancelledOrders && this.cancelledOrders.length > 0;
    }
    getOnLoadData() {
        debugger;
        this.isLoading = true;
        if(this.loggedAccount && this.loggedUser && this.productXimageUrl) {
            getOrdersOnLoad({acc: this.loggedAccount })
            .then(result => {
                if (result) {
                    this.upcomingOrders = [];
                    this.pendingOrders = [];
                    this.cancelledOrders = [];
                    this.completedOrders = [];
                    this.issueList = this.issueListString.split(',');
                    this.draftOrder = result?.draftOrder;
                    this.estimateList = result?.estimateList;
                    this.orders = result.orders.map(order => {
                        const newOrder = { ...order };
                        newOrder.OrderItems = order.OrderItems.map(item => {
                            return {
                                ...item,
                                imageUrl: (this.productXimageUrl[item.Product2Id]?.[0]) ? this.productXimageUrl[item.Product2Id]?.[0] : '/sfc/servlet.shepherd/version/download/' + pdtImg
                            }
                        });
                        newOrder.editable = order.Order_Status_External__c == 'Order Placed' ;
                        const addressParts = [
                                order.ShippingStreet,
                                order.ShippingCity,
                                order.ShippingState,
                                order.ShippingPostalCode,
                                order.ShippingCountry
                            ].filter(Boolean);
                        newOrder.shippingAddress = addressParts.join(', ');
                        newOrder.TotalAmount = new Intl.NumberFormat('en-US', {
                                                    style: 'currency',
                                                    currency: this.loggedUser.DefaultCurrencyIsoCode
                                                }).format(order.TotalAmount);
                        if (newOrder.Order_Status_External__c === 'Order Delivered') {
                            this.completedOrders.push(newOrder);
                        } else if (newOrder.Order_Status_External__c === 'Order Cancelled') {
                            this.cancelledOrders.push(newOrder);    
                        } else {
                            this.upcomingOrders.push(newOrder);
                        }
                        return newOrder;
                    });
                    this.statusSteps = Object.keys(result.trackStatus).map(key => ({
                        label: result.trackStatus[key]
                    }));
                    this.cancellationReason = Object.entries(result.cancellationReason).map(([key, value]) => ({ key, value }));
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.error(error);
                this.isLoading = false;
            })
        } else{
            console.log('Orders not loaded yet!');
            this.isLoading = false;
        }
    }

    handleCancellingReasonChange(event) {
        debugger;
        if(event.target.checked == true){
            this.cancellationReasonSelected.push(event.target.value);
        }else{
            const index = this.cancellationReasonSelected.findIndex(reason => reason === event.target.value);
            if (index !== -1) {
                this.cancellationReasonSelected.splice(index, 1);
            }
        }
    }

    editOrder(event) {
        debugger;
        this.showEditOrderModal = true;
        this.orderDetails = this.orders.find(order => order.Id === event.target.dataset.id);
        this.orderDetails = {
                ...this.orderDetails,
                OrderItems: this.orderDetails.OrderItems.map((item, index) => ({
                    ...item,
                    sn: index + 1,
                }))
        };
    }

    saveOrder(event) {
        debugger;
        const orderPayload = {
            Id: this.orderDetails.Id,
            OpportunityId: this.orderDetails.OpportunityId
        };
        const orderItemsPayload = this.orderDetails.OrderItems.map(item => ({
            Id: item.Id,
            Product2Id: item.Product2Id,
            Quantity: item.Quantity
        }));
        this.isLoading = true;
        editOrder({order: orderPayload, orderItem: orderItemsPayload})
        .then(result => {
            if(result == 'Success'){
                this.showEditOrderModal = false;
            }
            this.getOnLoadData();
            this.isLoading = false;
        })
        .catch(error => {
            console.log('Error occured while saving the order ===> ' + JSON.stringify(error));
            this.isLoading = false;
        });
    }

    cancelOrderRecord(event){
        debugger;
        const orderId = event.target.dataset.id;
        this.orderDetails = this.orders.find(order => order.Id === orderId);
        this.showCancelOrderPopup = true;
    }

    confirmCancel() {
        this.cancellationReasonScreen = true;
        this.showCancelOrderPopup = false;
    }

    handleMenuSelect(event) {
        const action = event.detail.value;
        const orderId = event.target.closest('lightning-button-menu').dataset.id || event.target.dataset.id;
        const key = event.target.dataset.key;
        switch (action) {
            case 'edit':
                this.editOrder({ target: { dataset: { id: orderId}}});
                break;
            case 'cancel':
                this.cancelOrderRecord({ target: { dataset: { id: orderId}}});
                break;
            case 'return':
                this.openReturnModal({ target: { dataset: { id: orderId}}});
                break;
            case 'buyAgain':
                this.reOrder({ target: { dataset: { id: orderId}}});
                break;
            case 'track':
                this.handleSidePanel({ target: { dataset: { id: orderId, key:'track' } } });
                break;
            case 'complete':
                this.handleSidePanel({ target: { dataset: { id: orderId, key:'complete' } } });
                break;
            case 'cancelled':
                this.handleSidePanel({ target: { dataset: { id: orderId, key:'cancel' } } });
                break;
            default:
                break;
        }
    }

    cancelSelectedOrder() {
        debugger;
        this.isLoading = true;
        cancelSelectedOrder({orderId: this.orderDetails.Id, cancellationReason: this.cancellationReasonSelected.join(';')})
        .then(result => {
            if(result == 'Success'){
                this.showCancelSuccess = true;
                this.cancellationReasonScreen = false;
                this.cancellationReasonSelected = [];
                this.getOnLoadData();
                this.isLoading = false;
            }else {
                console.error('Error occured while cancelling the order!')
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.log('Error occured while cancelling the order ===> ' + JSON.stringify(error));
            this.isLoading = false;
        })
    }

    handleCancelEvent() {
        debugger;
        this.closeSidePanel();
        this.showCancelOrderPopup = true;
    }

    closeCancellationReason() {
        this.cancellationReasonScreen = false;
        this.cancellationReasonSelected = [];
    }

    closeSuccessMeaasge() {
        this.showCancelSuccess = false;
        this.showReturnSuccess = false;
    }

    hideCancelOrderPopup(){
        this.quoteExpiryModal = false;
        this.showCancelOrderPopup = false;
        this.showMisMatchError = false;
        this.showNoAvailQuanty = false;
        this.showQuoteLineItems = false;
    }

    openReturnModal(event) {
        debugger;
        const orderId = event.target.dataset.id;
        const selectedOrder = this.orders.find(order => order.Id === orderId);
        if (selectedOrder && Array.isArray(selectedOrder.OrderItems)) {
            this.orderDetails = {
                ...selectedOrder,
                issue: '',
                OrderItems: selectedOrder.OrderItems.map((item, index) => ({
                    ...item,
                    sn: index + 1,
                    returnQty: 0
                }))
            };
        }
        this.showReturnModal = true;
    }

  handleChange(event) {
    if (event.target.name === 'issue') {
        this.selectedIssue = event.target.value;
        if (this.selectedIssue !== 'Others') {
            this.orderDetails.issue = this.selectedIssue;
        } else {
            this.orderDetails.issue = ''; // clear until user types
        }
    } 
    else if (event.target.name === 'returnQty') {
        const orderItem = this.orderDetails.OrderItems.find(item => item.Id === event.target.dataset.id);
        if (orderItem) {
            const value = parseInt(event.target.value, 10) || 0;
            orderItem.returnQty = value;

            // 🔹 Add validation logic
            if (value <= 0) {
                orderItem.errorMsg = 'Quantity cannot be  0 and negative';
            } else if (value > orderItem.Quantity) {
                orderItem.errorMsg = `Cannot return more than ${orderItem.Quantity}`;
            } else {
                orderItem.errorMsg = ''; // clear error if valid
            }
        }
    } 
    else if (event.target.name === 'updateQty') {
        const orderItem = this.orderDetails.OrderItems.find(item => item.Id === event.target.dataset.id);
        if (orderItem) {
            orderItem.Quantity = event.target.value;
        }
    }
}


    get showOtherInput() {
        return this.selectedIssue === 'Others';
    }

    handleOtherInput(event) {
        this.orderDetails.issue = event.target.value;
    }

 raiseReturn() {
    debugger;

    let hasError = false;
    let hasValidReturn = false;

    this.orderDetails.OrderItems.forEach(item => {
        const qty = parseInt(item.returnQty, 10) || 0;

        if (qty < 0) {
            item.errorMsg = 'Quantity cannot be negative';
            hasError = true;
        } else if (qty > item.Quantity) {
            item.errorMsg = `Cannot return more than ${item.Quantity}`;
            hasError = true;
        } else {
            item.errorMsg = '';
            if (qty > 0 && qty <= item.Quantity) {
                hasValidReturn = true;
            }
        }
    });

    if (hasError) {
        return;
    }

    if (!hasValidReturn) {
        this.allZeroError = 'Please enter at least one return quantity greater than 0.';
        return;
    } else {
        this.allZeroError = ''; 
    }

    const payload = {
        Id: this.orderDetails.Id,
        issue: this.orderDetails.issue,
        OrderItems: this.orderDetails.OrderItems
            .filter(item => item.returnQty > 0)
            .map(item => ({
                Id: item.Id,
                returnQty: item.returnQty
            }))
    };

    this.isLoading = true;

    createReturn({ order: payload })
        .then(result => {
            if (result === 'Success') {
                this.showReturnSuccess = true;
                this.orderDetails = {};
                this.showReturnModal = false;
                this.getOnLoadData();
                this.isLoading = false;
            } else {
                console.error('Error occurred while raising the return request!');
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.log('Error occurred while raising the return request ===> ' + JSON.stringify(error));
            this.isLoading = false;
        });
}


    closeReturn() {
        this.orderDetails = {};
        this.showReturnModal = false;
        this.showEditOrderModal = false;
    }

    handleSidePanel(event) {
        const selected = event.target.dataset.key;
        const orderId = event.target.dataset.id;
        this.orderDetails = this.orders.find(order => order.Id === orderId);
        this.showSidePanel = true;
        if(selected == 'track') {
            this.track = true;
            this.completeDetail = false;
            this.cancelledDetail = false;
        } else if(selected == 'complete') {
            this.track = false;
            this.completeDetail = true;
            this.cancelledDetail = false;
        } else if(selected == 'cancel') {
            this.track = false;
            this.completeDetail = false;
            this.cancelledDetail = true;
        }
    }

    reOrder(event) {
        var orderId;
        if(event?.detail?.orderId) {
            orderId = event.detail.orderId;
        } else {
            orderId = event.target.dataset.id;
        }
        if(orderId) {
            this.orderDetails = this.orders.find(order => order.Id === orderId);
            if(this.orderDetails.QuoteId && this.orderDetails.Quote.ExpirationDate) {
                const today = new Date();
                const quoteExpDate = new Date(this.orderDetails.Quote.ExpirationDate);
                if(quoteExpDate < today) {
                    this.quoteExpiryModal = true;
                    this.showSidePanel = false;
                    return;
                }
            }
            const productList = this.orderDetails.OrderItems.map(item => ({
                Id: item.Product2Id,
                Quantity: item.Quantity
            }));
            debugger;
            if(!this.draftOrder || !this.draftOrder.OrderItems||(this.draftOrder.QuoteId == this.orderDetails.QuoteId && this.draftOrder.Pricebook2Id ==  this.orderDetails.Pricebook2Id )){
                if(this.orderDetails.QuoteId){
                    if(this.orderDetails.Quote.Total_Remaining_Quantity__c<=0){
                        this.showNoAvailQuanty = true;
                        return;
                    }else{
                        this.currQlis = this.estimateList.find(q=>q.Id==this.orderDetails.QuoteId).QuoteLineItems;
                        this.QutlineItemsToDisplay = this.currQlis.map((qli,index)=>({
                            ...qli,
                            imageUrl: (this.productXimageUrl[qli.Product2Id]?.[0]) ? this.productXimageUrl[qli.Product2Id]?.[0] : '/sfc/servlet.shepherd/version/download/' + pdtImg,
                            sNo:index+1
                        }))
                        if(this.draftOrder.OrderItems){
                            this.QutlineItemsToDisplay = this.QutlineItemsToDisplay.map((item)=>{
                                if(this.draftOrder.OrderItems.find(oi=>oi.Product2Id==item.Product2Id)){
                                    const Quantity = item.Remaining_Quantity__c- this.draftOrder.OrderItems.find(oi=>oi.Product2Id==item.Product2Id).Quantity;
                                    return {
                                        ...item,
                                        Remaining_Quantity__c:Quantity>=0?Quantity:0
                                    }
                                }
                                return item;
                            })
                        }
                        if(this.QutlineItemsToDisplay?.every(item=>item.Remaining_Quantity__c<=0)){
                            this.showProceedButton = false;
                        }
                        this.quoteNumber = this.QutlineItemsToDisplay[0].Quote.QuoteNumber;
                        this.showQuoteLineItems = true;
                        return;
                    }
                }

                this.createOrder();
                
            }else{
                this.showMisMatchError= true;
            }
        }
    }
    createOrder(){
        debugger;
        this.isLoading = true;
        let productList = [];
        const quoteId = this.orderDetails.QuoteId;
        const quoteNum = this.orderDetails?.Quote?.QuoteNumber;
        if(quoteId){
            const quoteItems = this.estimateList.find(q=>q.Id==quoteId).QuoteLineItems;
            if(quoteItems){
                productList = this.QutlineItemsToDisplay
                    .filter(q => q.Remaining_Quantity__c > 0)
                    .map(q => ({
                        Id: q.Product2Id,
                        Quantity: q.Remaining_Quantity__c,
                        unitprice: q.UnitPrice
                    }));

            }
        }else{
            productList = this.orderDetails.OrderItems.map(item => ({
                Id: item.Product2Id,
                Quantity: item.Quantity
            }));
        }
        
        reOrder({acc: this.loggedAccount, productList: productList, user: this.loggedUser,divisionCode:this.orderDetails.Pricebook2.Name,estimate:quoteNum,projectId:this.orderDetails.Project__c})
        .then(result => {
            if(result == 'Success'){
                this.showSuccessModal = true;
                this.showSidePanel = false;
            }
            this.isLoading = false;
            this.showQuoteLineItems = false;
        })
        .catch(error => {
            console.log('Error occured while re-ordering ===> ' + JSON.stringify(error));
            this.isLoading = false;
        });
    }
    openComponent(event) {
        debugger;
        const compName = event.currentTarget.getAttribute('data-id');
        this.dispatchEvent(new CustomEvent('opencomponent', {
            detail: {
                component: compName
            }
        }));
    }

    handleCloseModal() {
        this.showSuccessModal = false;
        this.showErrorModal = false;
    }

    hideSidePanel(event){
        debugger;
        this.showSidePanel = event.detail;
    }

    closeSidePanel(){
        this.showSidePanel = false;
    }

    handleTabClick(event) {
        this.activeTab = event.target.dataset.id;
    }

    get tabs() {
        return [
            { id: 'upcoming', label: 'Upcoming', class: this.activeTab === 'upcoming' ? 'nav-link active' : 'nav-link' },
            // { id: 'pending', label: 'Pending', class: this.activeTab === 'pending' ? 'nav-link active' : 'nav-link' },
            { id: 'completed', label: 'Completed', class: this.activeTab === 'completed' ? 'nav-link active' : 'nav-link' },
            { id: 'cancelled', label: 'Cancelled', class: this.activeTab === 'cancelled' ? 'nav-link active' : 'nav-link' }
        ];
    }

    get isUpcoming() {
        return this.activeTab === 'upcoming';
    }

    get isPending() {
        return this.activeTab === 'pending';
    }

    get isCompleted() {
        return this.activeTab === 'completed';
    }

    get isCancelled() {
        return this.activeTab === 'cancelled';
    }
    handleOrderItemDelete(event) {
        const orderId = event.target.dataset.id;
        const orderItem = this.orderDetails.OrderItems.find(item => item.Id === orderId);
        if (orderItem) {
            this.orderDetails.OrderItems = this.orderDetails.OrderItems.filter(item => item.Id !== orderId);
        }
        this.orderDetails = {
                ...this.orderDetails,
                OrderItems: this.orderDetails.OrderItems.map((item, index) => ({
                    ...item,
                    sn: index + 1,
                }))
        };

    }
    get hasMiniumOrderItem(){
        return this.orderDetails.OrderItems.length > 1;
    }
}