import { LightningElement, api, track,wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import createOrder from '@salesforce/apex/createOrderFromQuoteController.createOrder';
import getSideBarOnLoadData from '@salesforce/apex/InitiateReturn_Controller.getSideBarOnLoadData';
import getQuotePurchaseOrderItems from '@salesforce/apex/createOrderFromQuoteController.getQuotePurchaseOrderItems';
import getPurchaseOrdersNames from '@salesforce/apex/createOrderFromQuoteController.getPurchaseOrdersNames';
import pdtImg from '@salesforce/label/c.Universal_Product_Image';
import { CurrentPageReference } from 'lightning/navigation';


export default class CreateOrderFromQuote extends LightningElement {
    @track productXimageUrl;
    @track quoteId;
    @track isLoading = false;
    @track quoteExpired = false;
    @track POLineItems=[];
    @track purchaseOrderItemsToUpdate=[];
    @track showPODetailsModal = false;
    @track showOrderFlow = false;
    @track showMainScreen = false;
    @track poNumber = '';
    @track itemsTodisplay=[];
    @track curPageNum;
    @track pageSize=4;
    @track noELIs=false;
    @track purchaseOrdersNames=[];
    @track showFirstScreen = false;
    @track showSecondScreen = false;
    @track hasPO=false;
    @track pendingPos = [];
    @track showVerificationPending = false;

    @api get recordId() {
        return this.quoteId;
    }
    set recordId(value) {
        debugger;
        this.quoteId = value;
        if(this.quoteId){
            // this.handleSearchPO();
            this.getPurchaseOrdsNames();
        }
        // this.createOrder();
    }
     @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }
 
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
 
        if (recordId && recordId !== this.quoteId) {
            this.quoteId = recordId;
            this.getPurchaseOrdsNames();
        }
    }
 
    async getPurchaseOrdsNames() {
    try {
        const result = await getPurchaseOrdersNames({ quoteId: this.quoteId });
            console.log('result', result);

            if (result) {
                const today = new Date();
                today.setHours(0, 0, 0, 0);

                const expiry = new Date(result?.rec?.ExpirationDate);
                expiry.setHours(0, 0, 0, 0);

                this.quoteExpired = today > expiry;

                this.purchaseOrdersNames = result.PONamesList || [];
                this.pendingPos = result.pendingPos || [];

                if (this.purchaseOrdersNames.length > 0) {
                    this.showSecondScreen = true;
                    this.showFirstScreen = false;
                } else {
                    this.showSecondScreen = false;
                    this.showFirstScreen = true;
                }
            }

            return result; 
        } catch (error) {
            console.error('Error fetching purchase orders:', error);
            throw error; 
        }
    }

    async handleCreatePO(event) {
        debugger;

        await this.getPurchaseOrdsNames();

        if (event.detail && event.detail.POName) {

            if (
                this.pendingPos &&
                this.pendingPos.length > 0 &&
                this.pendingPos.includes(event.detail.POName)
            ) {
                this.showToast(
                    'Error',
                    'Please verify documents before creating sales indent',
                    'error'
                );
                this.showVerificationPending = true;
                return;
            }

            this.poNumber = event.detail.POName;
            this.hasPO = true;
            this.showSecondScreen = true;
            this.showFirstScreen = false;

            this.handleSearchPO();
        }
    }


    handleSearchPO() {
        debugger;
    if (this.quoteId && this.productXimageUrl) {
        if(!this.hasPO && this.purchaseOrdersNames.length>0 && !this.purchaseOrdersNames.includes(this.poNumber)){
            this.showToast('Error','The Selected PO Does not Exist','error');
            return;
        }
        if(this.pendingPos && this.pendingPos.length>0 && this.pendingPos.includes(this.poNumber)){
                this.showToast('Error','Please verify the documents to proceed further or use diffrent Purchase order','error');
                // this.showVerificationPending = true;
                return;
        }

        this.getPurchaseOrderItems();
    }
}
    @wire(getSideBarOnLoadData)
    wiredSidebarItems(result) {
        debugger;
        this.isLoading = true;
        if (result.data) {
            this.productXimageUrl = result.data.productXimageUrl;           
            this.isLoading = false;
            // this.handleSearchPO();
        } else if (result.error) {
            console.error('Error fetching sidebar sections:', result.error);
            this.isLoading = false;
        }
    }

    getPurchaseOrderItems(){
        debugger;
        getQuotePurchaseOrderItems({ quoteId: this.quoteId,poNumber:this.poNumber })
        .then(result => {
            console.log('result', result);
            if(result){
                debugger
                
                if(result.POLineItems==undefined || result.POLineItems.length<=0 || result.POLineItems ==null){
                    this.showToast('Error','The Selected PO Does not Have Any Items with Available Quantity','error');
                    return;
                }else{
                    this.POLineItems = result.POLineItems.map((item,index)=>{
                        return {
                            ...item,
                            index:index+1,
                            imageUrl: (this.productXimageUrl[item.ProductId__c]?.[0]) ? this.productXimageUrl[item.ProductId__c]?.[0] : '/sfc/servlet.shepherd/version/download/' + pdtImg,
                            totalPrice:0,
                            productId:item.ProductId__c,
                            itemQty:0,
                            price: Number(item.Price__c/item.PO_Quantity__c).toLocaleString('en-IN', {
                                style: 'currency',
                                currency: 'INR',
                                maximumFractionDigits: 2
                            })

                        }
                    });
                    this.finalPOLineItems =this.POLineItems.filter(item=>item.itemQty>0);
                    setTimeout(() => {
                        const pagination = this.template.querySelector('c-custom-pagination-comp');
                        if (pagination) pagination.setPagination(this.pageSize);
                    });
                }
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.log('error', error);
        })
    }

    handleQuantityChange(event){
        debugger
        const id=event.target.dataset.id;
        this.POLineItems.forEach((item,index)=>{
            if(item.Id==id){
                    let value=Number(event.target.value);
                    if (value < 0 || isNaN(value)) {
                    value = 0;
                    event.target.value = 0; 
                    }
                    item.itemQty=value;
                    item.productId=item.ProductId__c;
                    item.Remaining_Quantity__c=item.Remaining_Quantity__c;
                    item.Consumed_Quantity__c=item.Consumed_Quantity__c;
                    item.totalPrice=(item.Price__c/item.PO_Quantity__c)*(item.itemQty);                
                    item.totalPrice= Number(item.totalPrice).toLocaleString('en-IN', {
                        style: 'currency',
                        currency: 'INR',
                        maximumFractionDigits: 2
                    })
            }
        })
        this.finalPOLineItems  = this.POLineItems.filter(item => item.itemQty>0);
        this.refreshItemsToDisplay();
    }
    handleCheckQuantities() {
        if(this.POLineItems && this.POLineItems.length > 0) {
            const invalidItem = this.POLineItems.find(
                item => item.itemQty > item.Remaining_Quantity__c
            );
            if(invalidItem) {
                this.showToast(
                    'Error',
                    `Quantity for ${invalidItem.ProductId__r.Name} exceeds available quantity (${invalidItem.Remaining_Quantity__c}).`,
                    'error'
                );
                return true; 
            }
        }
        return false; 
    }
    handleCreateOrder() {
        if(this.handleCheckQuantities()) {
            return; 
        }
        if(this.POLineItems.some(item => item.itemQty > 0)) {
            this.purchaseOrderItemsToUpdate = this.POLineItems
                .filter(item => item.itemQty > 0 && item.itemQty <= item.Remaining_Quantity__c)
                .map(item => ({  Id: item.Id, itemQty: item.itemQty,productId:item.productId, totalPrice: (item.Price__c/item.PO_Quantity__c)*(item.itemQty),consumed:item.Consumed_Quantity__c }));
            this.createOrder();
        } else {
            this.showToast('Error', 'Please select at least one product to create order!', 'error');
        }
    }

    createOrder() {
        this.isLoading = true;
        debugger;
        createOrder({estimateId:this.quoteId,purchaseOrderId: this.POLineItems[0].Purchase_Order__c,POItems:this.purchaseOrderItemsToUpdate })
        .then(result => {
            if(result == 'Success') {
                this.showToast('Success', 'Order created successfully!', 'success');
                console.log('result', result);
                this.isLoading = false;
                this.handleClose();
                this.closeQuickAction();
            }else{
                const msg=result.includes('Error')?'Your Order Is In Draft ,Because The Products  '+result.split('Error')[1]+' Does Not Have WareHouse Resource':'Error while creating order!';
                this.showToast('Error',msg , 'error');
                console.error('Error: ' + result);
                this.isLoading = false;
                this.handleClose();
                this.closeQuickAction();
            }
        })
        .catch(error => {
            console.log('error', error);
            this.isLoading = false;
        });
    }

    showToast(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }

    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handlePONumberChange(event){
        debugger;
        this.poNumber=event.target.value;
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
    handleChildCLose(event){
        this.handleClose();
        this.closeQuickAction();
    }
    jobPaginationCallback(event){
        debugger
        this.itemsTodisplay = event.detail.recordToDisplay || [];
        this.curPageNum = event.detail.curPage || 1;
        this.refreshItemsToDisplay();
    }
    refreshItemsToDisplay() {
        debugger;
        const page = this.curPageNum || 1;
        this.itemsTodisplay = [...this.POLineItems.slice((page - 1) * this.pageSize, page * this.pageSize)];
    }

}