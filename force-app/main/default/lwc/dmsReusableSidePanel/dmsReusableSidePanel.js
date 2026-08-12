import { LightningElement, api, track } from 'lwc';
import { loadStyle } from 'lightning/platformResourceLoader';
import poppinsFont from '@salesforce/resourceUrl/poppinsFont';
import outForDelivery from '@salesforce/resourceUrl/outForDelivery';

export default class DmsReusableSidePanel extends LightningElement {
    @api loggedAccount;
    @api loggedUser;
    @api cancelledDetail;
    @api completeDetail;
    @api track;
    @api orderDetails;
    @api returnDetails;
    @api isOrderDetails = false;
    @api isReturnDetails = false;
    @track outForDelivery = outForDelivery;
    @track steps;
    @track totalDiscount = 0;
    @track cgst = 0;
    @track sgst = 0;
    @track igst = 0;
    @track itemTotalFormatted;
    @track totalDiscountFormatted;
    @track cgstFormatted;
    @track sgstFormatted;
    @track igstFormatted;
    @api
    get statusSteps() {
        return this.steps;
    }
    set statusSteps(value) {
        this.steps = value;
        if(value){
            this.processData();
        }
    }
    @track _isShowContactUs;
    @api 
    get isShowContactUs() {
        return this._isShowContactUs;
    }   
    set isShowContactUs(value) {
        this._isShowContactUs = value;
    }

    processData(){
        debugger;
        // Map status to color
        const statusColorMap = {
            completed: 'icon-circle green',
            pending: 'icon-circle grey',
            cancelled: 'icon-circle red'
        };
        const iconNameMap = {
            'Order Placed': 'fa-solid fa-boxes-packing',
            'Submitted': 'fa-solid fa-file-circle-check',
            'Order Shipped': 'fa-solid fa-truck',
            'Order Out For Delivery': 'fa-solid fa-truck-plane',
            'Order Delivered': 'fa-solid fa-circle-check',
            'Order Cancelled': 'fa-solid fa-circle-xmark',
            'Return Placed': 'fa-solid fa-boxes-packing',
            'Return Processing': 'fa-solid fa-clock',
            'Return Picked-Up': 'fa-solid fa-truck',
            'Return Completed': 'fa-solid fa-circle-check',
        };
        // Get current order status
        const currentStatus = this.orderDetails ? this.orderDetails.Order_Status_External__c : this.returnDetails.Return_Status__c;
        // Create field -> date map
        const getStepDate = (label) => {
            const fieldName = label.replace(/\s+/g, '_') + '_Date_Time__c';
            const fullDate = this.orderDetails ? this.orderDetails[fieldName] : this.returnDetails[fieldName];
            if (!fullDate) return { date: null, time: null };
            const dateObj = new Date(fullDate);
            const date = dateObj.toDateString();
            const time = dateObj.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
            return { date, time };
        };
        // Filter & build steps
        let filteredSteps = [];
        if (currentStatus === 'Order Cancelled') {
            filteredSteps = ['Order Placed', 'Order Cancelled'];
        } else {
            filteredSteps = this.steps
                .map(step => step.label)
                .filter(label => label !== 'Order Cancelled');
        }
        this.steps = filteredSteps.map((label, index, arr) => {
            const { date, time } = getStepDate(label);
            let iconClass = statusColorMap.pending;
            if (currentStatus === 'Order Cancelled') {
                iconClass = (label === 'Order Placed') ? statusColorMap.completed : statusColorMap.cancelled;
            } else {
                const currentIndex = arr.indexOf(currentStatus);
                iconClass = index <= currentIndex ? statusColorMap.completed : statusColorMap.pending;
            }
            return {
                id: index + 1,
                label,
                date,
                time,
                icon: iconNameMap[label],
                iconClass,
                showLine: index !== arr.length - 1
            };
        });
        // cloning order details as lwc is not allowing to directly modifying this.orderDetails
        if(this.isOrderDetails){
            let clonedOrderDetails = { ...this.orderDetails };
            clonedOrderDetails.OrderItems = (clonedOrderDetails.OrderItems || []).map(item => {
                // this.itemTotal += item.TotalPrice ?? 0;
                // this.totalDiscount += item.Discount__c ?? 0;
                return {
                    ...item,
                    TotalPriceFormatted: new Intl.NumberFormat('en-US', {
                        style: 'currency',
                        currency: this.loggedUser.DefaultCurrencyIsoCode
                    }).format(item.TotalPrice)
                };
            });
            this.totalDiscount = this.orderDetails.Sales_Indent_Total_Discount__c;
            this.cgst = this.orderDetails.CGST_Amount__c;
            this.sgst = this.orderDetails.SGST_Amount__c;
            this.igst = this.orderDetails.IGST_Amount__c;
            this.orderDetails = clonedOrderDetails; // set after mutation
            this.itemTotalFormatted = this.orderDetails.TotalAmount;
            this.totalDiscountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(this.totalDiscount);
            this.cgstFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(this.cgst);
            this.sgstFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(this.sgst);
            this.igstFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(this.igst);
        }
    }

    closeSidePanel(){
        const customEvent = new CustomEvent('closesidepanel', {
            detail: false 
        });
        this.dispatchEvent(customEvent);
    }

    cancelOrderRecord() {
        debugger;
        this.dispatchEvent(new CustomEvent('cancelorder', {
            detail: {
                orderId: this.orderDetails.Id
            }
        }));
    }

    buyAgain() {
        debugger;
        this.dispatchEvent(new CustomEvent('reorder', {
            detail: {
                orderId: this.orderDetails.Id
            }
        }));
    }
}