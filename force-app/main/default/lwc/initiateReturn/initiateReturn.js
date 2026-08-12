import { LightningElement, wire, track ,api} from 'lwc';
import getReturnIssues from '@salesforce/apex/InitiateReturn_Controller.getReturnIssues';
import getSideBarOnLoadData from '@salesforce/apex/InitiateReturn_Controller.getSideBarOnLoadData';
import getOrdersOnLoad from '@salesforce/apex/InitiateReturn_Controller.getOrdersOnLoad';
import createReturn from '@salesforce/apex/DmsPortal_Controller.createReturn';
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { CloseActionScreenEvent } from 'lightning/actions';
import pdtImg from '@salesforce/label/c.Universal_Product_Image';
import { CurrentPageReference } from 'lightning/navigation';

export default class InitiateReturn extends LightningElement {
    @track issueOptions = [];
    @track selectedIssue;
    @track productXimageUrl;
    @track loggedUser;
    @track loggedAccount;
    @track isLoading = true;
    @track orders;
    @api recordId;
    @track orderDetails;
    @track closeModal = false;
    @track showReturnSuccess=false;
    @track showOtherIssue=false;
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
    @wire(getReturnIssues)
    wiredReturnIssues({ data, error }) {
        if (data) {
            this.issueOptions = data.map(item => ({
                label: item,
                value: item
            }));
        } else if (error) {
            console.error('Error while fetching labels', error);
        }
    }
     @wire(getSideBarOnLoadData)
    wiredSidebarItems(result) {
        debugger;
        this.isLoading = true;
        if (result.data) {
            this.productXimageUrl = result.data.productXimageUrl;
            this.loggedUser = result.data.loggedInUser;
            this.loggedAccount = result.data.loggedInAccount;

            this.getOnLoadData();
           
            this.isLoading = false;
        } else if (result.error) {
            console.error('Error fetching sidebar sections:', result.error);
            this.isLoading = false;
        }
    }
     getOnLoadData() {
        debugger;
        this.isLoading = true;
        if(this.isLoading) {
            getOrdersOnLoad()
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
                       
                        return newOrder;
                    });
                    
                }
                this.isLoading = false;

                const orderId = this.recordId;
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

    handleIssueChange(event){
        debugger;
        this.selectedIssue=event.detail.value;
    }

    handleChange(event) {
        debugger;
        this.selectedIssue = event.detail.value;
        if(this.selectedIssue == 'Others'){
            this.showOtherIssue=true;
        }else{
            this.showOtherIssue=false;
        }
        console.log('Selected Issue:', this.selectedIssue);
    }

    closeReturn(){
        this.closeModal=true;
        this.showReturnSuccess=false;
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();
    }

    validate() {
        const allValid = [...this.template.querySelectorAll('lightning-input', 'lightning-combobox')]
            .reduce((validSoFar, inputCmp) => {
                inputCmp.reportValidity();
                return validSoFar && inputCmp.checkValidity();
            }, true);
        return allValid;
    }

    raiseReturn() {
        debugger;
        this.validate();
        const returnItems = this.orderDetails.OrderItems
            .filter(item => item.returnQty && item.returnQty > 0)
            .map(item => ({
                Id: item.Id,
                returnQty: item.returnQty
            }));

        if (returnItems.length === 0) {
            this.showToast('error', 'Please enter return quantity for at least one product');
            return;
        }
        const items = JSON.parse(JSON.stringify(this.orderDetails.OrderItems));

        for (let item of items) {
            if (item.returnQty > item.Quantity) {
                this.showToast('error', 'Please enter return quantity less Than or equal to Quantity');
                return;
            }
        }

        if (!this.selectedIssue) {
            this.showToast('error', 'Please select a return reason');
            return;
        }

        this.isLoading = true;

        const payload = {
            Id: this.orderDetails.Id,
            issue: this.selectedIssue,
            OrderItems: returnItems
        };

        createReturn({ order: payload })
            .then(result => {
                if (result === 'Success') {
                    this.showToast('success', 'Return request raised successfully!');
                    this.dispatchEvent(new CloseActionScreenEvent());
                    this.closeQuickAction();
                } else {
                    this.showToast('error', 'Error occurred while raising the return request!');
                    this.closeModal = false;
                }
            })
            .catch(error => {
                console.error('Error occurred while raising the return request ===>', error);
                this.showToast('error', 'Unexpected error while raising return request');
            })
            .finally(() => {
                this.isLoading = false;
            });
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
    showToast(variant, message, title = 'Notification') {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
    handleQuantityChange(event) {
        debugger;
        const id = event.target.dataset.id;
        let value = parseInt(event.detail.value, 10);

        // Ensure NaN doesn’t break things
        if (isNaN(value)) {
            value = 0;
        }

        this.orderDetails = {
            ...this.orderDetails,
            OrderItems: this.orderDetails.OrderItems.map(item => {
                if (item.Id === id) {
                    // Validation: must be > 0 AND <= ordered qty
                    // if (value <= 0 || value > item.Quantity) {
                    //     // this.showToast(
                    //     //     'error',
                    //     //     `Return quantity must be between 1 and ${item.Quantity}`
                    //     // );
                    //     // Reset field visually & logically
                    //     event.detail.value = 0;
                    //     return { ...item, returnQty: 0 };
                    // }
                    return { ...item, returnQty: value };
                }
                return item;
            })
        };
    }
}