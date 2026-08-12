import { LightningElement, wire, track, api } from 'lwc';
// import { refreshApex } from '@salesforce/apex';
import scheme_appllied_image from '@salesforce/resourceUrl/scheme_appllied_image'
import order_placed from '@salesforce/resourceUrl/order_placed'
import getShoppingCartOnLoadData from '@salesforce/apex/DmsPortal_Controller.getShoppingCartOnLoadData';
import deleteOrderItems from '@salesforce/apex/DmsPortal_Controller.deleteOrderItems';
import updateCart from '@salesforce/apex/DmsPortal_Controller.updateCart';
import placeOrder from '@salesforce/apex/DmsPortal_Controller.placeOrder';
import updateOTPOnAccount from '@salesforce/apex/DmsPortal_Controller.updateOTPOnAccount';
import sendOTPToDealerEmail from '@salesforce/apex/DmsPortal_Controller.sendOTPToDealerEmail';
// import getDraftOrderAddressonLoad from '@salesforce/apex/DmsPortal_Controller.getDraftOrderAddressonLoad';
import pdtImg from '@salesforce/label/c.Universal_Product_Image'
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class DmsPortalShoppingCart extends LightningElement {
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }
    @api get loggedUser() {
        return this._loggedUser;
    }
    set loggedUser(value) {
        this._loggedUser = value;
        this.loadData();
    }
    @api
    get loggedAccount(){
        return this._loggedAccount;
    }
    set loggedAccount(value){
        this._loggedAccount = value;
        if(value){
            this.loadData();
            // this.getOrderShippAddrs();
        }
    };
    @api get productXimageUrl() {
        return this.productXimage;
    }
    set productXimageUrl(value) {
        this.productXimage = value;
        this.loadData();
    }
    @api get currecyConversion() {
        return this._currecyConversion;
    }
    set currecyConversion(value) {
        this._currecyConversion = value;
        this.loadData();
    }
    @api leadId = '';
    @track _loggedAccount;
    @track _loggedUser;
    @track productFamilies = {};
    // @track maxDiscountScheme = {};
    @track _currecyConversion;
    @track productXimage;
    @track currencyType;
    @track draftOrder;
    @track hasQuote=false;
    @track wiredResult;
    @track image1 = scheme_appllied_image;
    @track image2 = order_placed;
    @track orderProducts = [];
    @track shoppingCartItems = [];
    @track orderItems = [];
    @track schemes = [];
    @track applicablePreviousOrders = [];
    @track applicableScheme = {};
    @track validOrderIds = new Set();
    @track validOrderNums = new Set();
    @track validOrders = [];
    @track higherSchemesSuggestions = [];
    @track itemTotal = 0;
    @track billTotal = 0;
    @track totalDiscount = 0;
    @track extraDiscount = 0;
    @track discountInfo;
    @track currentOrderDiscount = 0;
    @track igst = 0;
    @track cgst = 0;
    @track sgst = 0;
    @track currentOrderDiscountFormatted;
    @track extraDiscountFormatted;
    @track itemTotalFormatted;
    @track billTotalFormatted;
    @track totalDiscountFormatted;
    @track igstFormatted;
    @track cgstFormatted;
    @track sgstFormatted;
    @track debounceTimeout;
    @track selectedAddr;
    @track stateCodeMap;
    @track isLoading = false;
    // @track schemeApplied = false;
    @track schemeAppliedModal = true;
    @track showErrorModal = false;
    @track orderPlacedScreen = false;
    @track mainScreen = true;
    @track addNewAddrComp = false;
    // @track orderShippingAddress = null;
    // @track showshipAddrs = false;
    @track showClearCart = false;
    @track tooltipVisible = false;
    @track oiToUpdate = [];
    @track quoteItems = {};
    @track showDealerOTPModal = false;

    showTooltip() {
        this.tooltipVisible = true;
    }

    hideTooltip() {
        this.tooltipVisible = false;
    }

    toggleTooltip() {
        this.tooltipVisible = !this.tooltipVisible;
    }

    get schemeInfoModal() {
        debugger;
        if(((this.applicableScheme && this.applicableScheme.Id) || this.higherSchemesSuggestions.length > 0) && this.schemeAppliedModal) return true;
        else return false;
    }

    get schemeApplied() {
        return this.totalDiscount > 0;
    }

    get getHigherScheme() {
        return this.higherSchemesSuggestions.length > 0;
    }

    get showBill() {
        return this.shoppingCartItems.length > 0;
    }

    get hasCartItems() {
        return  this.shoppingCartItems.length > 0;
    }
    get hasAddresses() {
        return  this.formattedAddresses.length > 0;
    }
    get hasSchemes() {
        return  this.schemes.length > 0;
    }
    get totalItemsCount() {
        return this.shoppingCartItems.reduce((total, item) => {
            return total + (item.Quantity || 0);
        }, 0);
    }

    get totalCartWeight() {
        return parseFloat(this.shoppingCartItems.reduce((total, item) => {
            // Assuming item.Weight is a number (like 1.1 for 1.1L)
            // and item.Quantity is the number of units
            const itemWeight = parseFloat(item.Weight) || 0;
            // const quantity = item.Quantity || 0;
            return total + itemWeight;
        }, 0)).toFixed(3);
    }

    loadData() {
        this.itemTotal = 0;
        this.billTotal = 0;
        this.totalDiscount = 0;
        this.itemTotalFormatted = '';
        this.billTotalFormatted = '';
        this.totalDiscountFormatted = '';
        this.shoppingCartItems = [];
        this.isLoading = true;
        console.log('lead id ===> ' + this.leadId);
        if(this.loggedAccount && this.loggedUser && this.currecyConversion && this.productXimageUrl) {
            getShoppingCartOnLoadData({accId: this.loggedAccount.Id})
            .then(result => {
                if(result){
                    this.draftOrder = result.draftOrder;
                    this.quoteItems = result.quoteItems;
                    this.hasQuote = result.draftOrder.QuoteId!=null && result.draftOrder.QuoteId!='';
                    this.stateCodeMap = result.stateCodeMap;
                    this.currencyType = this.currecyConversion.find(cur => cur.IsoCode == this.loggedUser.DefaultCurrencyIsoCode);
                    this.orderProducts = result.orderItems ? result.orderItems : [];
                    this.productFamilies = result.orderItems ? result.orderItems.reduce((obj, item) => {
                        obj[item.Product2.Family] = false;
                        // obj.schemeApplied = false;
                        return obj;
                    }, {}) : {};
                    this.schemes = result.schemes ? result.schemes.map(scheme => {
                        scheme.Effective_From__c = new Date(scheme.Effective_From__c);
                        scheme.Effective_To__c = new Date(scheme.Effective_To__c);
                        return {
                            ...scheme,
                            applied: false,
                            applicable: this.productFamilies.hasOwnProperty(scheme.Product_Group__c)
                        }
                    }) : [];
                    this.previousOrders = result.previousOrders.map(item => {
                        item.ActivatedDate = new Date(item.ActivatedDate);
                        return item; 
                    });
                    this.addresses = result.address.map((addr, index) => ({
                        Id : index,
                        address : addr
                    }));
                    this.formattedAddresses = result.address.map((addr, index) => {
                        // let shipAddr = addr.address;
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
                        console.log('formattedShipAddr ---> ' + formattedShipAddr);
                        if(index == 0){
                            this.selectedAddr = {
                                Id : index,
                                address : addr,
                                selected : true
                            };
                            return {
                                Id : index,
                                address : formattedShipAddr,
                                selected : true
                            }
                        } else {
                            return {
                                Id : index,
                                address : formattedShipAddr,
                                selected : false
                            }
                        }
                    });
                    if(result.orderItems){
                        if(this.draftOrder?.QuoteId == null) {
                            this.applicableScheme = result.orderItems.length > 0 ? this.calculateScheme() : {};
                        }else{
                            this.applicableScheme = {};
                        }
                        this.shoppingCartItems = result.orderItems.map(item => {
                            // this.itemTotal = this.itemTotal + (item.Quantity * item.ListPrice);
                            // this.billTotal = this.billTotal + (item.Quantity * item.ListPrice);
                            return {
                                'Id': item.Id,
                                'Name': item.Product2.Name,
                                'Type': item.Product2.Family,
                                'Weight_per_Unit__c': item?.Product2?.Weight_per_Unit__c ? item.Product2.Weight_per_Unit__c : 0,
                                'Weight': item.Product2.Weight_per_Unit__c ? parseFloat(item.Product2.Weight_per_Unit__c * (item.Quantity ? item.Quantity : 0)).toFixed(3) : 0,
                                'UOM': item.Product2.QuantityUnitOfMeasure ? item.Product2.QuantityUnitOfMeasure : '',
                                'ListPrice': item.ListPrice,
                                'UnitPrice': item.UnitPrice,
                                'Discount__c': item.Discount__c,
                                'Tax__c': item.Product2?.Tax__c ? item.Product2.Tax__c : 0,
                                'Price': new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(item.UnitPrice),
                                'TotalPrice': item.TotalPrice,
                                'Quantity': item.Quantity,
                                'imageUrl': (this.productXimageUrl[item.Product2Id]?.[0]) ? this.productXimageUrl[item.Product2Id]?.[0] : '/sfc/servlet.shepherd/version/download/' + pdtImg,
                                'OrderId': item.OrderId,
                                'WarehouseState': item.Source_Warehouse__r?.Address__StateCode__s ? item.Source_Warehouse__r.Address__StateCode__s : '',
                                'Scheme__c': '',
                                'CGST__c': 0,
                                'SGST__c': 0,
                                'IGST__c': 0,
                                'CGST_Amount__c': 0,
                                'SGST_Amount__c': 0,
                                'IGST_Amount__c': 0,
                                'hidePlus': this.quoteItems?.[item.Product2Id] != null && item.Quantity >= this.quoteItems[item.Product2Id]
                            }
                        });
                        if(this.applicableScheme?.Id) {
                            this.applyScheme({target: {dataset: {id: this.applicableScheme.Id}}});
                        }else {
                        // this.extraDiscount = this.applicablePreviousOrders.
                            this.updateGst();
                        }
                    } else {
                        // this.shoppingCartItems = [];
                        this.itemTotal = 0;
                        this.billTotal = 0;
                        this.cgst = 0;
                        this.sgst = 0;
                        this.igst = 0;
                        this.cgstFormatted = '';
                        this.sgstFormatted = '';
                        this.igstFormatted = '';
                        this.itemTotalFormatted = '';
                        this.billTotalFormatted = '';
                    }
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.log('Error: ' + JSON.stringify(error));
                this.isLoading = false;
            })
        }
    }

    // getOrderShippAddrs(){
    //     debugger;
    //     this.isLoading = true;
    //     getDraftOrderAddressonLoad({accId:this.loggedAccount.Id})
    //     .then(result=>{
    //         if(result!=''){
    //             this.orderShippingAddress=result;
    //             if(this.orderShippingAddress!=''){
    //                 this.showshipAddrs=true;
    //             }
    //         }
    //         this.isLoading = false;
    //     })
    //     .catch(error=>{
    //         console.log('error ========> ' + JSON.stringify(error));
    //         this.showshipAddrs=false;
    //         this.isLoading = false;
    //     })
    // }

    calculateScheme() {
        debugger;
        const orderItems = this.draftOrder?.OrderItems || [];
        if (orderItems.length === 0) return;
        const orderFamilies = [...new Set(orderItems.map(i => i?.Product2?.Family).filter(Boolean))];
        if (orderFamilies.length === 0) return;
        const schemes = (this.schemes || []).filter(s => orderFamilies.includes(s.Product_Group__c));
        const previousOrders = (this.previousOrders || []).filter(order =>
            order?.OrderItems?.some(item => orderFamilies.includes(item?.Product2?.Family ?? ''))
        );
        const currentItems = (this.orderProducts || []).map(item => ({
            ...item,
            // OrderId: item.OrderId,
            ActivatedDate: new Date(),
        }));
        const allOrderItems = [
            ...previousOrders.flatMap(order =>
                (order.OrderItems || []).map(item => ({
                    ...item,
                    OrderId: order.Id,
                    ActivatedDate: order.ActivatedDate,
                    state: order.ShippingStateCode,
                    country: order.ShippingCountryCode
                }))
            ),
            ...currentItems
        ]
        const familyToItems = new Map();
        for (const item of allOrderItems) {
            const family = item?.Product2?.Family;
            if (!family || !item.ActivatedDate) continue;
            if (!familyToItems.has(family)) familyToItems.set(family, []);
            familyToItems.get(family).push(item);
        }
        var schemeXdiscount = new Map();
        const schemIdXscheme = new Map(schemes.map(s => [s.Id, s]));
        for (const scheme of schemes) {
            const discountPct = parseFloat(scheme.Discount__c) || 0;
            const family = scheme.Product_Group__c;
            const type = scheme.Scheme_Type__c;
            const items = familyToItems.get(family) || [];
            const validItems = items.filter(i => {
                const inDateRange =
                    i.ActivatedDate >= scheme.Effective_From__c &&
                    i.ActivatedDate <= scheme.Effective_To__c;
                const hasExtraDiscount =
                    scheme.Discount__c - (i.Total_Discount_Percent__c ? i.Total_Discount_Percent__c : 0) > 0;
                const countryMatches =
                    !scheme.Region__CountryCode__s || 
                    i.country === scheme.Region__CountryCode__s;
                const stateMatches =
                    !scheme.Region__StateCode__s ||
                    i.state === scheme.Region__StateCode__s;
                return inDateRange && hasExtraDiscount && countryMatches && stateMatches;
            });
            var applicable = false;
            if(type === 'Value-Based') {
                const totalValue = validItems.reduce((totalValue, i) => {
                                        return totalValue + ((i.Quantity ? i.Quantity : 0) * (i.UnitPrice ? i.UnitPrice : 0));
                                    }, 0);
                applicable = totalValue >= parseFloat(scheme.Minimum_Value__c) && totalValue <= parseFloat(scheme.Maximum_Value__c);
            }
            if(type === 'Quantity-Based') {
                const totalQuantity = validItems.reduce((totalQuantity, i) => {
                                            return totalQuantity + (i.Quantity ? i.Quantity : 0);
                                        }, 0);
                applicable = totalQuantity >= parseFloat(scheme.Minimum_Quantity__c) && totalQuantity <= parseFloat(scheme.Maximum_Quantity__c);
            }
            if(type === 'Weight-Based') {
                const totalWeight = validItems.reduce((totalWeight, i) => {
                                        return totalWeight + (i.Total_Weight_kg__c ? i.Total_Weight_kg__c : 0);
                                    }, 0);
                applicable = totalWeight >= parseFloat(scheme.Minimum_Weight__c) && totalWeight <= parseFloat(scheme.Maximum_Weight__c);
            }
            var discount = 0;
            if(applicable) {
                discount = validItems.reduce((sum, i) => {
                                const qty = parseFloat(i.Quantity) || 0;
                                const price = parseFloat(i.UnitPrice) || 0;
                                return sum + qty * price * (discountPct / 100);
                            }, 0);
            }
            schemeXdiscount.set(scheme.Id, Math.round(discount * 100) / 100);
        }
        let maxDiscountScheme = null;
        let maxDiscountValue = 0;
        for (const [schemeId, discount] of schemeXdiscount.entries()) {
            if (discount > maxDiscountValue) {
                maxDiscountValue = discount;
                maxDiscountScheme = schemIdXscheme.get(schemeId);
            }
        }
        // this.schemeXdiscount = schemeXdiscount;
        // this.maxDiscountScheme = maxDiscountScheme;
        this.validOrderIds = new Set(
            (familyToItems.get(maxDiscountScheme?.Product_Group__c) || [])
                .filter(
                    i => {
                        const inDateRange =
                            i.ActivatedDate >= maxDiscountScheme.Effective_From__c &&
                            i.ActivatedDate <= maxDiscountScheme.Effective_To__c;
                        const hasExtraDiscount =
                            maxDiscountScheme.Discount__c - (i.Total_Discount_Percent__c ? i.Total_Discount_Percent__c : 0) > 0;
                        const countryMatches =
                            !maxDiscountScheme.Region__CountryCode__s || 
                            i.country === maxDiscountScheme.Region__CountryCode__s;
                        const stateMatches =
                            !maxDiscountScheme.Region__StateCode__s ||
                            i.state === maxDiscountScheme.Region__StateCode__s;
                        return inDateRange && hasExtraDiscount && countryMatches && stateMatches;
                    }
                )
                .map(i => i.OrderId)
        );
        this.validOrderNums = new Set(
            (familyToItems.get(maxDiscountScheme?.Product_Group__c) || [])
                .filter(
                    i => {
                        const inDateRange =
                            i.ActivatedDate >= maxDiscountScheme.Effective_From__c &&
                            i.ActivatedDate <= maxDiscountScheme.Effective_To__c;
                        const hasExtraDiscount =
                            maxDiscountScheme.Discount__c - (i.Total_Discount_Percent__c ? i.Total_Discount_Percent__c : 0) > 0;
                        const countryMatches =
                            !maxDiscountScheme.Region__CountryCode__s || 
                            i.country === maxDiscountScheme.Region__CountryCode__s;
                        const stateMatches =
                            !maxDiscountScheme.Region__StateCode__s ||
                            i.state === maxDiscountScheme.Region__StateCode__s;
                        return inDateRange && hasExtraDiscount && countryMatches && stateMatches;
                    }
                )
                .map(i => i?.Order?.OrderNumber)
        );
        this.validOrders = (previousOrders || []).filter(order => this.validOrderIds.has(order.Id));
        // this.maxDiscountValue = maxDiscountValue;
        console.log('Highest discount scheme:', maxDiscountScheme?.Name, maxDiscountValue);
        const higherSchemesSuggestions = [];
        for (const scheme of schemes) {
            if (maxDiscountScheme && scheme.Id === maxDiscountScheme.Id) continue;
            const discountPct = parseFloat(scheme.Discount__c) || 0;
            const family = scheme.Product_Group__c;
            const type = scheme.Scheme_Type__c;
            const items = familyToItems.get(family) || [];
            const validItems = items.filter(
                i =>{
                    const inDateRange =
                        i.ActivatedDate >= scheme.Effective_From__c &&
                        i.ActivatedDate <= scheme.Effective_To__c;
                    const hasExtraDiscount =
                        scheme.Discount__c - (i.Total_Discount_Percent__c ? i.Total_Discount_Percent__c : 0) > 0;
                    const countryMatches =
                        !scheme.Region__CountryCode__s || 
                        i.country === scheme.Region__CountryCode__s;
                    const stateMatches =
                        !scheme.Region__StateCode__s ||
                        i.state === scheme.Region__StateCode__s;
                    return inDateRange && hasExtraDiscount && countryMatches && stateMatches;
                }
            );
            const totalValue = validItems.reduce((sum, i) => sum + ((i.Quantity || 0) * (i.UnitPrice || 0)), 0);
            const totalQuantity = validItems.reduce((sum, i) => sum + (i.Quantity || 0), 0);
            const totalWeight = validItems.reduce((sum, i) => sum + (i.Total_Weight_kg__c || 0), 0);
            let remaining = 0;
            let requirementType = '';
            let currentAchieved = 0;
            let minRequired = 0;
            if (type === 'Value-Based') {
                requirementType = 'Value';
                minRequired = parseFloat(scheme.Minimum_Value__c) || 0;
                currentAchieved = totalValue;
            } else if (type === 'Quantity-Based') {
                requirementType = 'Quantity';
                minRequired = parseFloat(scheme.Minimum_Quantity__c) || 0;
                currentAchieved = totalQuantity;
            } else if (type === 'Weight-Based') {
                requirementType = 'Weight';
                minRequired = parseFloat(scheme.Minimum_Weight__c) || 0;
                currentAchieved = totalWeight;
            }
            // how much more needed
            remaining = Math.max(0, minRequired - currentAchieved);
            // only consider if higher discount and still achievable
            if (discountPct > (parseFloat(maxDiscountScheme?.Discount__c) || 0) && remaining > 0) {
                const increasePct = discountPct - (parseFloat(maxDiscountScheme?.Discount__c) || 0);
                higherSchemesSuggestions.push({
                    schemeName: scheme.Name,
                    schemeType: type,
                    family: family,
                    discountIncreasePct: Math.round(increasePct * 100) / 100,
                    remainingToQualify: Math.round(remaining * 100) / 100,
                    requirementType: requirementType,
                    weight: requirementType === 'Weight',
                    quantity: requirementType === 'Quantity',
                    value: requirementType === 'Value'
                });
            }
        }
        this.higherSchemesSuggestions = Array.from(
            new Map(
                higherSchemesSuggestions.map(scheme => [
                    `${scheme.discountIncreasePct}-${scheme.remainingToQualify}-${scheme.requirementType}`,
                    scheme
                ])
            ).values()
        );
        console.log('Higher discount schemes achievable:', JSON.stringify(this.higherSchemesSuggestions));
        return maxDiscountScheme;
    }

    updateGst() {
        debugger;
        this.itemTotal = 0;
        this.billTotal = 0;
        this.totalDiscount = 0;
        this.cgst = 0;
        this.sgst = 0;
        this.igst = 0;
        this.currentOrderDiscount = 0;
        this.extraDiscount = 0;
        this.currentOrderDiscountFormatted = '';
        this.extraDiscountFormatted = '';
        this.discountInfo = '';
        this.cgstFormatted = '';
        this.sgstFormatted = '';
        this.igstFormatted = '';
        this.itemTotalFormatted = '';
        this.billTotalFormatted = '';
        this.totalDiscountFormatted = '';
        const state = this.selectedAddr?.address?.state;
        const selectedStateCode = this.stateCodeMap && state ? this.stateCodeMap[state] : null;
       // const interStateShipping = Object.keys(this.stateCodeMap).includes(state) ? state == 'Karnataka' : Object.values(this.stateCodeMap).includes(state) ? state == 'KA' : false;
        this.shoppingCartItems.forEach(item => {
            //interstate
            const warehouseState = item.WarehouseState;
            this.itemTotal = this.itemTotal + ((item.Quantity ? item.Quantity : 0) * (item.UnitPrice ? item.UnitPrice : 0));
            let currentPdtCgst = 0;
            let currentPdtSgst = 0;
            let currentPdtIgst = 0;
            let currentCgstPercent = 0;
            let currentSgstPercent = 0;
            let currentIgstPercent = 0;
            this.totalDiscount += item.Discount__c ? item.Discount__c : 0;
            if(selectedStateCode && warehouseState && selectedStateCode === warehouseState)
               // if(interStateShipping)
                    {
                currentCgstPercent = (item.Tax__c ? (item.Tax__c/2) : 0);
                currentSgstPercent = (item.Tax__c ? (item.Tax__c/2) : 0);
                currentPdtCgst = parseFloat(((((item.Quantity ? item.Quantity : 0) * (item.UnitPrice ? item.UnitPrice : 0)) - (item.Discount__c ? item.Discount__c : 0)) * (item.Tax__c ? (item.Tax__c/2)/100 : 0)).toFixed(2));
                currentPdtSgst = parseFloat(((((item.Quantity ? item.Quantity : 0) * (item.UnitPrice ? item.UnitPrice : 0)) - (item.Discount__c ? item.Discount__c : 0)) * (item.Tax__c ? (item.Tax__c/2)/100 : 0)).toFixed(2));
                this.cgst = this.cgst + currentPdtCgst;
                this.sgst = this.sgst + currentPdtSgst;
                this.igst = 0;
            }
            //else if(!interStateShipping) 
            else{
                currentIgstPercent = (item.Tax__c ? item.Tax__c : 0);
                currentPdtIgst = parseFloat(((((item.Quantity ? item.Quantity : 0) * (item.UnitPrice ? item.UnitPrice : 0)) - (item.Discount__c ? item.Discount__c : 0)) * (item.Tax__c ? item.Tax__c/100 : 0)).toFixed(2));
                this.igst = this.igst + currentPdtIgst;
                this.cgst = 0;
                this.sgst = 0;
            }
            item.CGST__c = currentCgstPercent;
            item.SGST__c = currentSgstPercent;
            item.IGST__c = currentIgstPercent;
            item.CGST_Amount__c = currentPdtCgst;
            item.SGST_Amount__c = currentPdtSgst;
            item.IGST_Amount__c = currentPdtIgst;
        });
        this.currentOrderDiscount = this.totalDiscount;
        if(this.applicableScheme) {
            for (let order of this.validOrders) {
                if (!order.OrderItems) continue;
                for (let item of order.OrderItems) {
                    if (item?.Product2?.Family === this.applicableScheme?.Product_Group__c) {
                        this.totalDiscount += (parseFloat(
                            ((this.applicableScheme.Discount__c * item.TotalPrice) / 100).toFixed(2)) - (parseFloat(((item.Total_Discount_Percent__c ? item.Total_Discount_Percent__c : 0) * item.TotalPrice) / 100).toFixed(2))
                        );
                        item.Extra_Discounts_Info__c = item.Extra_Discounts_Info__c ? (item.Extra_Discounts_Info__c + ', Provides ' + (this.applicableScheme.Discount__c - (this.item?.Total_Discount_Percent__c ? this.item?.Total_Discount_Percent__c : 0)) + '% discount to ' + this.draftOrder.OrderNumber) : ('Provides ' + (this.applicableScheme.Discount__c - (this.item?.Total_Discount_Percent__c ? this.item?.Total_Discount_Percent__c : 0)) + '% discount to ' + this.draftOrder.OrderNumber);
                        item.Total_Discount_Percent__c = (item?.Total_Discount_Percent__c ? item.Total_Discount_Percent__c : 0) + (this.applicableScheme.Discount__c - (this.item?.Total_Discount_Percent__c ? this.item?.Total_Discount_Percent__c : 0))
                        this.oiToUpdate.push(item);
                        // item.Scheme__c = selectedScheme.Id;
                        // this.totalDiscount += item.Discount__c;   // add discount
                    }
                }
            }
        }
        this.extraDiscount = this.totalDiscount - this.currentOrderDiscount;
        const orderNums = [...this.validOrderNums].filter(v => v).join(', ');

        this.discountInfo = this.extraDiscount 
            ? `Extra Discount worth ${
                new Intl.NumberFormat('en-US', {
                    style: 'currency',
                    currency: this.currencyType.IsoCode
                }).format(this.extraDiscount)
            } due to ${orderNums} orders`
            : 'No Extra Discount!';

        this.extraDiscountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.extraDiscount);
        console.log('currentOrderDiscount', this.currentOrderDiscount);
        this.currentOrderDiscountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.currentOrderDiscount);
        this.billTotal = (this.itemTotal - this.totalDiscount) + (this.cgst + this.sgst + this.igst);
        this.cgstFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.cgst);
        this.sgstFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.sgst);
        this.igstFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.igst);
        this.itemTotalFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.itemTotal);
        this.billTotalFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.billTotal);
        this.totalDiscountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.totalDiscount);
    }

    handleAddrSelect(event) {
        const selectedAddrId = event.target.dataset.id;
        this.formattedAddresses = this.formattedAddresses.map(addr => ({
            ...addr,
            selected: addr.Id == selectedAddrId
        }));
        this.selectedAddr = this.addresses.find(addr => addr.Id == selectedAddrId);
        this.updateGst();
    }

    openAddNewAddrComp() {
        debugger;
        this.addNewAddrComp = true;
    }

    closeSidePanel() {
        this.addNewAddrComp = false;
    }

    hideSidePanel(event) {
        debugger;
        this.addNewAddrComp = event.detail;
    }

    handleMinus(event) {
        debugger;
        const itemId = event.target.dataset.id;
         if(this.hasQuote){
            if(this.quoteItems){
                const curItem = this.orderProducts.find(item=>item.Id==itemId);
                const quany = this.quoteItems[curItem.Product2Id];
                if(curItem.Quantity-1<quany){
                    this.shoppingCartItems = this.shoppingCartItems.map((item)=>{
                        if(item.Id==itemId){
                            return {
                                ...item,
                                hidePlus:false
                            }
                        }
                        return item;
                    })

                }
            }
        }
        this.updateQuantity(itemId, -1);
        clearTimeout(this.debounceTimeout);
        this.debounceTimeout = setTimeout(() => {
            this.handleQuantityUpdate();
        }, 2000);
    }

    handlePlus(event) {
        debugger;
        const itemId = event.target.dataset.id;
        //If it is Quote Item ,then can't increase quantity more than remaining quantity
        if(this.hasQuote){
            if(this.quoteItems){
                const curItem = this.orderProducts.find(item=>item.Id==itemId);
                const quany = this.quoteItems[curItem.Product2Id];
                if(curItem.Quantity+1 >=quany){
                    this.shoppingCartItems = this.shoppingCartItems.map((item)=>{
                        if(item.Id==itemId){
                            return {
                                ...item,
                                hidePlus:true
                            }
                        }
                        return item;
                    })
                    console.log('You cannot increase the quanity more than remaining quantity');

                }
            }
        }
        this.updateQuantity(itemId, 1);
        clearTimeout(this.debounceTimeout);
        this.debounceTimeout = setTimeout(() => {
            this.handleQuantityUpdate();
        }, 2000);
    }

    updateQuantity(itemId, quantityChange) {
        // this.itemTotal = 0;
        // this.billTotal = 0;
        // this.totalDiscount = 0;
        this.orderProducts = this.orderProducts.map(item => {
            let newQuantity = item.Quantity ? item.Quantity : 0;
            if (item.Id == itemId) {
                const currentQty = Number(item.Quantity) || 0;
                newQuantity = Math.max(1, currentQty + quantityChange);
            }
            // this.itemTotal += (newQuantity * item.ListPrice);
            // this.billTotal += (newQuantity * item.ListPrice);
            return {
                ...item,
                Quantity: newQuantity,
                Total_Weight_kg__c: item?.Product2?.Weight_per_Unit__c ? Math.round(item?.Product2?.Weight_per_Unit__c * newQuantity * 10000) / 10000 : 0
                // Weight: item?.Product2?.Weight_per_Unit__c ? parseFloat(item?.Product2?.Weight_per_Unit__c * newQuantity).toFixed(2) : 0
            };
        });
        this.shoppingCartItems = this.shoppingCartItems.map(item => {
            if(item.Id == itemId) {
                const newQuantity2 = Math.max(1, item.Quantity + quantityChange);
                item.Quantity = newQuantity2;
                item.Weight = item?.Weight_per_Unit__c ? parseFloat(item?.Weight_per_Unit__c * newQuantity2).toFixed(3) : 0
                const newDiscount2 = item.Scheme__c ? parseFloat((((this.schemes.find(scheme => scheme.Id == item.Scheme__c).Discount__c * item.UnitPrice) / 100) * newQuantity2).toFixed(2)) : 0;
                item.Discount__c = newDiscount2;
            }
            // this.totalDiscount += item.Discount__c;
            return item;
        });
        this.updateGst();
        // this.itemTotalFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.itemTotal);
        // this.billTotalFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.billTotal);
        // this.totalDiscountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.totalDiscount);
    }

    handleDelete(event) {
        const cartItemToDelete = event.target.dataset.id;
        const cartItemsToDeleteList = [cartItemToDelete];
        this.isLoading = true;
        deleteOrderItems({orderItemIds: cartItemsToDeleteList})
        .then(result => {
            if(result){
                console.log(result);
                result == 'Success' ? this.loadData() : console.log('Error');
            }
            this.isLoading = false;
        })
        .catch(error => {
            console.log(JSON.stringify(error));
            this.isLoading = false;
        });
    }

    handleQuantityInput(event) {
        debugger;
        const itemId = event.target.dataset.id;
        const updatedQuantity = event.target.value;
        this.orderProducts = this.orderProducts.map(item => {
            var newQuantity = item.Quantity;
            if (item.Id == itemId) {
                newQuantity = Math.max(1, updatedQuantity);
            }
            return {
                ...item,
                Quantity: newQuantity,
                Total_Weight_kg__c: item?.Product2?.Weight_per_Unit__c ? Math.round(item?.Product2?.Weight_per_Unit__c * newQuantity * 10000) / 10000 : 0
            };
        });
        this.shoppingCartItems = this.shoppingCartItems.map(item => {
            if(item.Id == itemId) {
                item.Quantity = Math.max(1, updatedQuantity);
                item.Weight = item?.Weight_per_Unit__c ? parseFloat(item?.Weight_per_Unit__c * Math.max(1, updatedQuantity)).toFixed(3) : 0
                const newDiscount2 = item.Scheme__c ? parseFloat((((this.schemes.find(scheme => scheme.Id == item.Scheme__c).Discount__c * item.UnitPrice) / 100) * Math.max(1, updatedQuantity)).toFixed(2)) : 0;
                item.Discount__c = newDiscount2;
            }
            return item;
        });
        this.updateGst();
        this.handleQuantityUpdate();
    }

    handleQuantityUpdate() {
        updateCart({updatedOrderItems: this.orderProducts})
        .then(result => {
            if(result){
                console.log(result);
                // result == 'Success' ? this.loadData() : console.log(result);
            }
        })
        .catch(error => console.log('Error while updating cart ===> ' + JSON.stringify(error)));
    }

    applyScheme(event) {
        debugger;
        const selectedSchemeId = event.target.dataset.id;
        var selectedScheme;
        this.schemes.forEach(scheme => {
            if(this.productFamilies[scheme.Product_Group__c] == false) {
                if(scheme.Id == selectedSchemeId) {
                    this.productFamilies[scheme.Product_Group__c] = true;
                    selectedScheme = scheme;
                    scheme.applied = true;
                }
            } else {
                if(scheme.Id == selectedSchemeId) {
                    this.showErrorModal = true;
                }
            }
        });
        // this.totalDiscount = 0;
        for(let item of this.shoppingCartItems) {
            if(item.Type == selectedScheme.Product_Group__c){
                item.Discount__c = parseFloat(((selectedScheme.Discount__c * item.TotalPrice) / 100).toFixed(2));
                item.Scheme__c = selectedScheme.Id;
                // this.totalDiscount += item.Discount__c;
            }
        }
        this.updateGst();
        // this.billTotal -= this.totalDiscount;
        // this.billTotalFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.billTotal);
        // this.totalDiscountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.totalDiscount);
        // this.schemeAppliedModal = true;
        // this.schemeApplied = true;
    }

    removeScheme(event) {
        debugger;
        const selectedSchemeId = event.target.dataset.id;
        var selectedScheme = this.schemes.find(scheme => scheme.Id == selectedSchemeId);
        this.schemes.forEach(scheme => {
            // if(this.productFamilies[scheme.Product_Group__c] == true) {
                this.productFamilies[scheme.Product_Group__c] = false;
                if(scheme.Id == selectedSchemeId) {
                    selectedScheme = scheme;
                    scheme.applied = false;
                }
            // } else {
            //     this.showErrorModal = true; 
            // }
        });
        // var totalDiscount = 0;
        for(let item of this.shoppingCartItems) {
            if(item.Type == selectedScheme.Product_Group__c){
                // this.totalDiscount -= item.Discount__c;
                item.Discount__c = 0;
                item.Scheme__c = '';
            }
        }
        this.updateGst();
        // this.billTotal = this.itemTotal;
        // this.billTotal = this.itemTotal - this.totalDiscount;
        // this.billTotalFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.billTotal);
        // this.totalDiscountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this.currencyType.IsoCode}).format(this.totalDiscount);
        // this.schemeApplied = this.totalDiscount > 0 ? true : false;
    }

    placeOrder() {
        // this.showToast('Error', 'You encountered some errors when trying to save this record. We cant save this record because the “r_Opportunity After Insert/Update Sync” process failed. Give your Salesforce admin these details. This error occurred when the flow tried to update records: FIELD_CUSTOM_VALIDATION_EXCEPTION: You cannot change the stage to Closed as the child Sales Opportunity is yet to be closed!. You can look up ExceptionCode values in the SOAP API Developer Guide. Error ID: 123890181-88813 (1424967667)ook up ExceptionCode values in the SOAP API Developer Guide. Error ID: 123890181-88813 (1424967667)', 'error');
        // return;
        debugger;
        var today = new Date();
        var expiryDate = new Date();
        if(this.draftOrder?.Quote?.ExpirationDate) {
            expiryDate = new Date(this.draftOrder.Quote.ExpirationDate);
        }
        if( expiryDate < today) {
            this.showClearCart = true;
            return;
        }
        this.orderItems = this.shoppingCartItems.map(item => {
            return {
                Id: item.Id,
                Quantity: item.Quantity,
                Discount__c: item.Discount__c,
                Total_Price__c: ((item.Totalprice ? item.Totalprice : 0) - (item.Discount__c ? item.Discount__c : 0)) + ((item.CGST_Amount__c ? item.CGST_Amount__c : 0) + (item.SGST_Amount__c ? item.SGST_Amount__c : 0) + (item.IGST_Amount__c ? item.IGST_Amount__c : 0)),
                OrderId: item.OrderId,
                Scheme__c: item.Scheme__c,
                CGST__c: item.CGST__c,
                SGST__c: item.SGST__c,
                IGST__c: item.IGST__c,
                CGST_Amount__c: item.CGST_Amount__c,
                SGST_Amount__c: item.SGST_Amount__c,
                IGST_Amount__c: item.IGST_Amount__c,
                Total_Discount_Percent__c: this.applicableScheme?.Discount__c
            }
        });
        this.isLoading = true;
        placeOrder({orderLineItems: this.orderItems, orderAddr: JSON.stringify(this.selectedAddr.address), leadId: this.leadId, discountInfo: this.discountInfo, oiToUpdate: this.oiToUpdate})
        .then(result => {
            if(result == 'Success'){
                this.loadData();
                this.orderPlacedScreen = true;
                this.mainScreen = false;
                this.isLoading = false;
            }else {
                console.log('Error while placing order');
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.log('Error while placing order ===> ' + JSON.stringify(error));
            this.isLoading = false;
        })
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
        if(this.showClearCart == true) {
            // for(let item of this.shoppingCartItems) {
            //     var event = {target : {dataset: {id: item.Id}}};
            //     this.handleDelete(event);
            // }
            this.isLoading = true;
            deleteOrderItems({orderItemIds: this.shoppingCartItems.map(item => item.Id)})
            .then(result => {
                if(result){
                    console.log(result);
                    result == 'Success' ? this.loadData() : console.log('Error');
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.log(JSON.stringify(error));
                this.isLoading = false;
            });
        }
        this.showClearCart = false;;
        this.schemeAppliedModal = false;
        this.showErrorModal = false;
    }

    handleShowDiscountInfo() {
        this.schemeAppliedModal = true;
    }
    @track showEnterOtpModal = false;
    @track showEmailNotFound = false;
    @track errorMessage = 'Failed to Send OTP';
    @track otp ;
    @track dealerEmail = '';
    sendOTPToDealer(){
        debugger;
        this.showInvalidOtp = false;
        this.errorMsg = '';
        if((this.draftOrder?.End_User__c  && this.draftOrder?.End_User__r?.OTP__c) || (this.draftOrder?.AccountId && this.draftOrder?.Account?.OTP__c) ){
            this.otp = this.draftOrder?.End_User__r?.OTP__c || this.draftOrder?.Account?.OTP__c ;
            this.dealerEmail = this.draftOrder?.End_User__r?.Email__c || this.draftOrder?.Account?.Email__c ;
            this.showEnterOtpModal = true;
        }else{
            sendOTPToDealerEmail({draftOrderId : this.draftOrder?.Id})
            .then(result=>{
                if(result?.msg=='Success' && result?.otp!=null){
                    this.showEnterOtpModal = true;
                    this.otp = result?.otp;
                    this.dealerEmail = result?.email;
                }else{
                    this.showEmailNotFound = true;
                    this.errorMessage = result?.msg;
                }
            })
            .catch(error=>{
                console.log('Failed to send OTP');
            })
        }
    }
    handleOTPSubmit(){
        debugger;
        const currOtp = this.enteredOtp;
        if(currOtp.length !==6 ){
            this.showInvalidOtp = true;
            this.errorMsg = 'Please enter 6 digit code';
            return;
        }else if(currOtp != this.otp){
            this.showInvalidOtp = true;
            this.errorMsg = 'Incorrect Code';
            return;
        }
        this.updateOTP();
        this.placeOrder();

    }
    updateOTP(){
        updateOTPOnAccount({draftOrderId : this.draftOrder?.Id})
        .then(result=>{
            console.log('OTP updated on account');
        })
        .catch(error=>{
            console.log('error while updating the account');
        })
    }
    handleOTPCancel(){
        debugger;
        this.showEmailNotFound = false;
        this.showEnterOtpModal = false;
        this.showInvalidOtp = false;
    }
    otpInputs = [0, 0, 0, 0, 0, 0];
    otpValues = ['', '', '', '', '', ''];
    @track showInvalidOtp = false;
    @track errorMsg ;

    handleOtpChange(event) {
        const index = parseInt(event.target.dataset.index, 10);
        const value = event.target.value.replace(/[^0-9]/g, '');

        event.target.value = value;

        this.otpValues[index] = value;

        const inputs = this.template.querySelectorAll('.otp-input');

        if (value && index < inputs.length - 1) {
            inputs[index + 1].focus();
        }

        if (!value && index > 0) {
            inputs[index - 1].focus();
        }
    }

    get enteredOtp() {
        return this.otpValues.join('');
    }
}