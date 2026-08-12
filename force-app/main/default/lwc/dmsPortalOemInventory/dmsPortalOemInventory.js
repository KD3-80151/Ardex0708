import { LightningElement, track, api } from 'lwc';
import getOEMInventoryData from '@salesforce/apex/DmsPortal_Controller.getOEMInventoryData';
import addToCart from '@salesforce/apex/DmsPortal_Controller.addToCart';
import getShoppingCartOnLoadData from '@salesforce/apex/DmsPortal_Controller.getShoppingCartOnLoadData';
import ValidateEstimate from '@salesforce/apex/DmsPortal_Controller.ValidateEstimate';
import checkEstimateValidation from '@salesforce/apex/DmsPortal_Controller.checkEstimateValidation';
import getAddressessOf05and22 from '@salesforce/apex/DmsPortal_Controller.getAddressessOf05and22';
import getPricesOfProducts from '@salesforce/apex/DmsPortal_Controller.getPricesOfProducts';
import saveDivisionalCodeOnSalesIndent from '@salesforce/apex/DmsPortal_Controller.saveDivisionalCodeOnSalesIndent';
import clearCart from '@salesforce/apex/DmsPortal_Controller.clearCart';
import pdtImg from '@salesforce/label/c.Universal_Product_Image'

export default class DmsPortalOemInventory extends LightningElement {
    @api get loggedAccount() {
        return this._loggedAccount;
    };
    set loggedAccount(value) {
        this._loggedAccount = value;
        if (value) {
            this.getOnLoadData();
        }
    };
    @api accId;
    @api get loggedUser() {
        return this._loggedUser;
    };
    set loggedUser(value) {
        this._loggedUser = value;
        if (value) {
            this.getOnLoadData();
        }
    };
    // @api get pdtXpbe() {
    //     return this._pdtXpbe;
    // }
    // set pdtXpbe(value) {
    //     this._pdtXpbe = value;
    //     if(value) {
    //         this.getOnLoadData();
    //     }
    // }
    // @api get allPdts() {
    //     return this._allProducts;
    // }
    // set allPdts(value) {
    //     this._allProducts = value;
    //     if(value) {
    //         this.getOnLoadData();
    //     }
    // }
    // @api get productXimageUrl() {
    //     return this._productXimageUrl;
    // }
    // set productXimageUrl(value) {
    //     this._productXimageUrl = value;
    //     if(value) {
    //         this.getOnLoadData();
    //     }
    // }
    @track isLoading = false;
    @track pdtXpbe = {};
    @track allPdts = [];
    @track productXimageUrl = {};
    @track allProducts = [];
    @track selectedProductDetails = {};
    @track selectedSubtype = '';
    @track productsToDisplay = [];
    @track productFamilies = [];
    @track sortingOptions = [{ label: 'Low to High', value: 'ascending' }, { label: 'High to Low', value: 'descending' }];
    @track viewOptions = [{ label: 'List', value: 'list' }, { label: 'Tiles', value: 'tile' }];
    @track productForAddToCart;
    @track showSidePanel = false;
    @track showTypeAndSubtypes = true;
    @track showSuccessModal = false;
    @track isMobile = false;
    @track tileView = true;
    @track listView = false;
    @track showErrorModal = false;
    @track familyOptions = [];
    @track filteredFamily = '-'
    @track offset = {'-': 12};
    // @track pdtShowing = 12;
    @track pageSize = 12;
    @track showProvisionCodesModal = false;
    @track divisioncodes = [];
    @track show0522MOdal = false;
    @track addNewAddrComp = false;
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
    @track showIntimateToOWner = false;
    @track estimateOptions;
    @track showProvisionCodesModalParent = false;
    @track showClearCart = false;
    @track projectOptions = [];
    @track notAvailableProj = [];
    @track selectedProjectId = '';
    @track searchProjectKey = '';
    @track filteredOptions = [];
    @track hasQuote=false;
    @track show05NotExistance=false;
    @track hasProductFamily = true;
    @track showSelectFamily = false;

    connectedCallback() {
        this.isMobile = window.innerWidth <= 768;
        if (this.isMobile) {
            this.tileView = true;
            this.listView = false;
            this.viewOptions = [{ label: 'Tiles', value: 'tile' }, { label: 'List', value: 'list' }];
        } else {
            this.tileView = false;
            this.listView = true;
        }
    }

    // getOnLoadData() {
    //     debugger;
    //     this.isLoading = true;
    //     // if(this.allPdts && this.productXimageUrl && this.pdtXpbe){
    //     if (this.loggedAccount && this.loggedUser) {
    //         let divisionCode = '';
    //         let currCode = '';
    //         divisionCode = this.loggedAccount.Division_Code__c?.split(';')[0];
    //         currCode = this.loggedUser.DefaultCurrencyIsoCode;
    //         // getOEMInventoryData()
    //         getOEMInventoryData({ offset: (this.offset[this.filteredFamily] - this.pageSize), pageSize: this.pageSize, divisionCode: divisionCode, currCode: currCode, loggedAccId: this.loggedAccount.Id, filter: this.filteredFamily })
    //             .then(result => {
    //                 if (result) {
    //                     // this.productXimageUrl = result.productXimageUrl;
    //                     this.numberItemsInCart = result.numberItemsInCart;
    //                     this.endUser = result.endUserId;
    //                     this.familyOptions = [{ label: "All", value: "all" },
    //                     ...Object.keys(result.prodFamiliesPickValues).map(picklistval => ({
    //                         label: picklistval,
    //                         value: result.prodFamiliesPickValues[picklistval]
    //                     }))];
    //                     this.offset = this.familyOptions.reduce((acc, option) => {
    //                         acc[option.value] = 12;
    //                         return acc;
    //                     }, {});
    //                     const existingIds = new Set(this.allPdts.map(pdt => pdt.Id));
    //                     const newPdts = result.allPdts.filter(pdt => !existingIds.has(pdt.Id));
    //                     this.allPdts = this.allPdts.concat(newPdts);
    //                     // this.allPdts = this.allPdts.concat(result.allPdts);
    //                     Object.keys(result.productXpricebookentry).forEach(key => {
    //                         if (!this.pdtXpbe.hasOwnProperty(key)) {
    //                             this.pdtXpbe[key] = result.productXpricebookentry[key];
    //                         }
    //                     });
    //                     // this.pdtXpbe = Object.assign({}, this.pdtXpbe, result.productXpricebookentry);
    //                     Object.keys(result.productXimageUrl).forEach(key => {
    //                         if (!this.productXimageUrl.hasOwnProperty(key)) {
    //                             this.productXimageUrl[key] = result.productXimageUrl[key];
    //                         }
    //                     });
    //                     // this.productXimageUrl = Object.assign({}, this.productXimageUrl, result.productXimageUrl);
    //                     this.allProducts = this.allPdts.map(item => {
    //                         return {
    //                             ...item,
    //                             image: (this.productXimageUrl[item.Id]?.[0]) ? this.productXimageUrl[item.Id]?.[0] : '/sfc/servlet.shepherd/version/download/068fs00000005VxAAI',
    //                             unitPrice: (this.pdtXpbe[item.Id]?.UnitPrice) ? this.pdtXpbe[item.Id]?.UnitPrice : 0.0,
    //                             formattedPrice: (this.pdtXpbe[item.Id]?.UnitPrice) ? new Intl.NumberFormat('en-US', { style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode }).format(this.pdtXpbe[item.Id]?.UnitPrice) : new Intl.NumberFormat('en-US', { style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode }).format(0),
    //                             stockClass: 'success',
    //                             stockStatus: 'In Stock',
    //                             quantity: 0,
    //                             selected: false
    //                         }
    //                     });
    //                     this.productsToDisplay = this.allProducts;
    //                     console.log('allProducts: ' + JSON.stringify(this.allProducts[0]));
    //                     // this.allProducts = this.allPdts.map(item => {
    //                     //     return{  
    //                     //         ...item, 
    //                     //         image: (this.productXimageUrl[item.Id]?.[0]) ? this.productXimageUrl[item.Id]?.[0]: '/sfc/servlet.shepherd/version/download/068fs00000005VxAAI', 
    //                     //         unitPrice: (this.pdtXpbe[item.Id]?.UnitPrice) ? this.pdtXpbe[item.Id]?.UnitPrice : 0.0,
    //                     //         formattedPrice: (this.pdtXpbe[item.Id]?.UnitPrice) ? new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(this.pdtXpbe[item.Id]?.UnitPrice) : new Intl.NumberFormat('en-US', {style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode}).format(0),
    //                     //         stockClass: 'success', 
    //                     //         stockStatus: 'In Stock', 
    //                     //         quantity: 0, 
    //                     //         selected: false
    //                     //     }
    //                     // });
    //                     // this.productsToDisplay=this.allProducts;
    //                     // console.log('allProducts: ' + JSON.stringify(this.allProducts[0]));

    //                 }
    //                 this.isLoading = false;
    //                 this.getListPricesOfProducts();
    //             }).catch(error => {
    //                 console.log('Error while getting OEM Inventory data ---> ' + JSON.stringify(error));
    //                 this.isLoading = false;
    //             })
    //     } else {
    //         console.log('All prodicts data is not loaded yet!');
    //         this.isLoading = false;
    //     }
    // }
    // getListPricesOfProducts() {
    //     this.isLoading = true;
    //     getPricesOfProducts({ accId: this.loggedAccount.Id, loggedUser: this.loggedUser })
    //         .then(result => {
    //             if (result.priceMap != null) {
    //                 const estimateListPriceList = result.priceMap;
    //                 this.allProducts = this.allProducts.map(prod => {
    //                     let listPrice = estimateListPriceList[prod.Id];

    //                     return {
    //                         ...prod,
    //                         sortPrice: listPrice,
    //                         formattedListPrice: listPrice
    //                             ? new Intl.NumberFormat('en-US', { style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode }).format(listPrice)
    //                             : new Intl.NumberFormat('en-US', { style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode }).format(0)
    //                     };
    //                 });
    //                 this.productsToDisplay = this.productsToDisplay.map(prod => {
    //                     let listPrice = estimateListPriceList[prod.Id];

    //                     return {
    //                         ...prod,
    //                         sortPrice: listPrice,
    //                         formattedListPrice: listPrice
    //                             ? new Intl.NumberFormat('en-US', { style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode }).format(listPrice)
    //                             : new Intl.NumberFormat('en-US', { style: 'currency', currency: this.loggedUser.DefaultCurrencyIsoCode }).format(0)
    //                     };
    //                 });
    //             }
    //             if (result.divisionCodeExist != '-') {
    //                 debugger
    //                 this.showProvisionCodesModalParent = false;
    //                 this.selectedDivisionCode = '-';
    //                 this.userEstimate = '';
    //                 this.showselectedDivisionCode = result.divisionCodeExist;
    //                 console.log('Divisoncode' + result.divisionCodeExist);
    //             }
    //             else {
    //                 debugger;
    //                 this.showProvisionCodesModalParent = true;
    //                 this.showselectedDivisionCode = result.divisionCodeExist;
    //                 console.log('Divisoncode2' + result.divisionCodeExist);
    //             }
    //             this.isLoading = false;
    //         }).catch(error => {
    //             this.isLoading = false;
    //             console.log('Error while getting list prices of products ---> ' + JSON.stringify(error));
    //         })
    // }
async getOnLoadData() {
    // this.isLoading = true;

    if (!this.loggedAccount || !this.loggedUser) {
        console.log('All products data is not loaded yet!');
        this.isLoading = false;
        return; // nothing to await
    }

    try {
        let divisionCode = this.loggedAccount.Division_Code__c?.split(';')[0];
        let currCode = this.loggedUser.DefaultCurrencyIsoCode;

        // Await the Apex call so we can await getOnLoadData()
        const result = await getOEMInventoryData({
            offset: (this.offset[this.filteredFamily] - this.pageSize),
            pageSize: this.pageSize,
            divisionCode: divisionCode,
            currCode: currCode,
            loggedAccId: this.loggedAccount.Id,
            filter: this.filteredFamily
        });

        if (result) {
            console.log('Raw Apex Result:', JSON.stringify(result));
            console.log(' Raw Products From Apex:', JSON.stringify(result.allPdts));


            this.numberItemsInCart = result.numberItemsInCart;
            this.endUser = result.endUserId;
            if((this.endUser || this.numberItemsInCart > 0) && this.endUser != this.accId) {
                this.isLoading = false;
                this.showClearCart = true;
                return;
            }
            this.hasQuote = result.hasQuote;
            this.hasProductFamily = result.hasProductFamily;
            if(this.hasProductFamily){
                this.filteredFamily = result.productFamily;
            }

            // Setup family options
            this.familyOptions = [
                { label: "--None--", value: "none" },
                ...Object.keys(result.prodFamiliesPickValues).map(picklistval => ({
                    label: picklistval,
                    value: result.prodFamiliesPickValues[picklistval]
                }))
            ];

            // Reset offset for all families
            if(Object.keys(this.offset).length <= 1) {
                this.offset = this.familyOptions.reduce((acc, option) => {
                    acc[option.value] = 12;
                    return acc;
                }, {});
            }

            // Add only new products
            const existingIds = new Set(this.allPdts.map(pdt => pdt.Id));
            const newPdts = result.allPdts.filter(pdt => !existingIds.has(pdt.Id));
            this.allPdts = this.allPdts.concat(newPdts);
            this.allPdts.forEach(item => {
                const existing = this.allProducts.find(p => p.Id === item.Id);
                if (existing) {
                    item.quantity = existing.quantity;
                    item.selected = existing.selected // preserve existing quantity
                } else {
                    item.quantity = 0; // new products start with 0
                    item.selected = false;
                }
            });

            // Add only new pricebook entries
            Object.keys(result.productXpricebookentry).forEach(key => {
                if (!this.pdtXpbe.hasOwnProperty(key)) {
                    this.pdtXpbe[key] = result.productXpricebookentry[key];
                }
            });

            // Add only new image URLs
            Object.keys(result.productXimageUrl).forEach(key => {
                if (!this.productXimageUrl.hasOwnProperty(key)) {
                    this.productXimageUrl[key] = result.productXimageUrl[key];
                }
            });

            // Map to allProducts
            this.allProducts = this.allPdts.map(item => ({
                ...item,
                image: this.productXimageUrl[item.Id]?.[0] || '/sfc/servlet.shepherd/version/download/' + pdtImg,
                unitPrice: this.pdtXpbe[item.Id]?.UnitPrice || 0.0,
                formattedPrice: new Intl.NumberFormat('en-US', {
                    style: 'currency',
                    currency: this.loggedUser.DefaultCurrencyIsoCode
                }).format(this.pdtXpbe[item.Id]?.UnitPrice || 0),
                stockClass: 'success',
                stockStatus: 'In Stock',
                quantity: item.quantity,
                selected: item.selected,
                weight: item.Weight_per_Unit__c || 'N/A'

            }));
            if(this.filteredFamily == '-') {
                this.productsToDisplay = this.allProducts;
            } else {
                this.productsToDisplay = this.allProducts.filter(p => p.Family == this.filteredFamily);
            }
            console.log('allProducts: ', this.allProducts[0]);
            this.projectOptions = result?.allProjects?.map(proj => ({ label: proj.Name, value: proj.Id })) || [];
            this.notAvailableProj = result?.notAvailableProj?.map(proj => ({ label: proj.Name, value: proj.Id })) || [];
            console.log('projectOptions: ', JSON.stringify(this.projectOptions));
        }

        // Await the inner call too
        await this.getListPricesOfProducts();
        if(this.filteredFamily=='none'|| this.filteredFamily=='-' || this.filteredFamily=='' || ( (this.selectedDivisionCode=='-' || this.selectedDivisionCode==''))){
            debugger;
            this.handleAddToCart1();
        }
        
        if(!this.hasProductFamily && (this.filteredFamily=='none'|| this.filteredFamily=='-' || this.filteredFamily=='')){
            debugger;
            this.showProvisionCodesModal = true;
        }

    } catch (error) {
        console.error('Error while getting OEM Inventory data ---> ', JSON.stringify(error));
    } finally {
        this.isLoading = false;
    }
}
async getListPricesOfProducts() {
    debugger;
    this.isLoading = true;
    try {
        const result = await getPricesOfProducts({
            accId: this.loggedAccount.Id,
            loggedUser: this.loggedUser,
            divisionCode : this.showselectedDivisionCode
        });

        if (result.priceMap != null) {
            const estimateListPriceList = result.priceMap;

            const formatPrice = (listPrice) =>
                new Intl.NumberFormat('en-US', {
                    style: 'currency',
                    currency: this.loggedUser.DefaultCurrencyIsoCode
                }).format(listPrice || 0);

            this.allProducts = this.allProducts.map(prod => ({
                ...prod,
                sortPrice: estimateListPriceList[prod.Id],
                formattedListPrice: formatPrice(estimateListPriceList[prod.Id])
            }));

            this.productsToDisplay = this.productsToDisplay.map(prod => ({
                ...prod,
                sortPrice: estimateListPriceList[prod.Id],
                formattedListPrice: formatPrice(estimateListPriceList[prod.Id])
            }));
        }

        if (result.divisionCodeExist !== '-') {
            this.showProvisionCodesModalParent = false;
            this.selectedDivisionCode = '-';
            this.userEstimate = '';
            this.showselectedDivisionCode = result.divisionCodeExist;
        } else {
            this.showProvisionCodesModalParent = true;
            this.showselectedDivisionCode = result.divisionCodeExist;
        }

    } catch (error) {
        console.error('Error while getting list prices of products ---> ', JSON.stringify(error));
    } finally {
        this.isLoading = false;
    }
}
    getAddressForDiCodes() {
        debugger;
        this.isLoading = true;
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
                   

                    // console.log('Raw Addresses => ', JSON.stringify(this.addressesOf0708));
                    // console.log('Formatted Addresses => ', JSON.stringify(this.formattedAddressesOf0708));
                    // console.log('Selected Address => ', JSON.stringify(this.selected0708address));
                     this.formattedAddresses = this.formattedAddresses.map((a, i) => ({
                        ...a,
                        selected: i === 0
                    }));
                    if (this.formattedAddresses.length > 0) {
                        const first = this.formattedAddresses[0];
                        this.selectedAddr = this.addresses.find(a => a.id === first.id);
                    }
                    console.log('Final formattedAddresses =>', JSON.stringify(this.formattedAddresses));
                    this.isLoading = false;
                     this.show0522MOdal = true;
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

    closeSidePanel() {
        debugger
        this.addNewAddrComp = false;
    }

    hideSidePanel(event) {
        debugger;
        this.addNewAddrComp = false;
        this.hideSidePanel2(event);
    }
    async showMore() {
        // this.pdtShowing += this.pageSize;
        this.offset[this.filteredFamily] += this.pageSize;
        const code = this.showselectedDivisionCode;
        await this.getOnLoadData();
        debugger;
        this.hasProductFamily = true;
        this.showselectedDivisionCode = code;
    }

    handleMinus(event) {
        debugger;
        const itemId = event.target.dataset.id;
        this.updateQuantity(itemId, -1);
    }

    handlePlus(event) {
        debugger;
        const itemId = event.target.dataset.id;
        this.updateQuantity(itemId, 1);
    }

    updateQuantity(itemId, quantityChange) {
        this.productsToDisplay.forEach(item => {
            let newQuantity = item.quantity;
            if (item.Id == itemId) {
                const currentQty = Number(item.quantity) || 0;
                newQuantity = Math.max(0, currentQty + quantityChange);
            }
            item.quantity = newQuantity;
        });
    }

    get filteredSubtypes() {
        return this.productSubtypes
            .filter(st => st.type === this.selectedType)
            .map(st => ({
                ...st,
                stockClass: `stock-badge ${st.stockClass}`,
                style: `background-image: url('${st.image}'); background-size: cover; background-position: center;`
            }));
    }

    get isAllSelected() {
        return this.productsToDisplay.every(item => item.selected);
    }

    handleTypeClick(event) {
        debugger;
        const typeName = event.target.dataset.type;
        this.selectedType = typeName;
        this.selectedSubtype = '';
        this.showTypeAndSubtypes = true;
        this.productTypes = this.productTypes.map((type) => ({
            ...type,
            class: type.name === typeName ? 'nav-link active' : 'nav-link'
        }));
    }

    handleSubtypeClick(event) {
        debugger;
        const subtype = event.currentTarget.dataset.subtype;
        this.selectedSubtype = subtype;
        this.productsToDisplay = this.allProducts
            .filter(p => p.Family === subtype)
            .map(p => ({
                ...p,
                stockBadgeClass: 'badge bg-' + p.stockClass
            }));
        this.showTypeAndSubtypes = false;
    }

    handleBackClick() {
        debugger;
        this.selectedSubtype = '';
        this.productsToDisplay = [];
        this.showTypeAndSubtypes = true;
    }

    handleProductClick(event) {
        debugger;
        const productId = event.currentTarget.dataset.id;
        this.selectedProductDetails = this.allProducts.find(p => p.Id === productId);
        this.showSidePanel = true;
    }

    closeSidePanel() {
        this.showSidePanel = false;
    }

    handleAddToCart(event) {
        debugger;
        if(this.tileView) {
            const itemId = event.target.dataset.id;
            this.productForAddToCart = this.productsToDisplay.filter((product) => product.Id == itemId && product.quantity > 0);
        } else if(this.listView) {
            this.productForAddToCart = this.productsToDisplay.filter((product) => product.selected == true && product.quantity > 0);
        }
        if(this.productForAddToCart.length > 0) {
            this.productForAddToCart = this.productForAddToCart.map(pdt => {
                return{
                    Id: pdt.Id,
                    Quantity: parseFloat(pdt.quantity).toFixed(2)
                }
            });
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
        addToCart({ acc: this.loggedAccount, productList: this.productForAddToCart, user: this.loggedUser, billAddrs: this.billAddrs, shipAddrs: this.orderShipAddress, divisionCode: this.selectedDivisionCode, estimate: this.userEstimate, endUser: this.accId, projectId: this.selectedProjectId,productFamily:this.filteredFamily })
        .then(result => {
            if (result == 'Success') {
                this.productsToDisplay.forEach((product) => {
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

            console.log('Products with formatted price => ', JSON.stringify(this.productsToDisplay));

        })
        .catch(error => {
            console.log('Error while adding to cart ---> ' + JSON.stringify(error));
            this.isLoading = false;
        })
        }else {
            this.showErrorModal = true;
        }
    }
    //save divisiona code on order on success of adding cart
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
    //chenchulakshmi
    handleAddToCart1(event) {
        debugger;
        if(this.filteredFamily != 'none' && this.filteredFamily !='-' && this.filteredFamily!='' && this.showselectedDivisionCode.length>1){
            return;
        }
        this.show05NotExistance=false;
        this.divisioncodes=[];
        // if (this.tileView) {
        //     const itemId = event.target.dataset.id;
        //     this.productForAddToCart = this.productsToDisplay.filter((product) => product.Id == itemId && product.quantity > 0);
        // } else if (this.listView) {
        //     this.productForAddToCart = this.productsToDisplay.filter((product) => product.selected == true && product.quantity > 0);
        // }
        // if (this.productForAddToCart.length > 0) {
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
            this.is07Or08Code = false;
            this.productForAddToCart = this.productForAddToCart.map(pdt => {
                return {
                    Id: pdt.Id,
                    Quantity: parseFloat(pdt.quantity).toFixed(2),
                    unitPrice: pdt.sortPrice
                }
            });
            // if (this.showProvisionCodesModalParent == false) {
            //     debugger
            //     this.handleAddToCart();
            // }
        // } else {
        //     this.showErrorModal = true;
        //     return;
        // }
        if((this.endUser || this.numberItemsInCart > 0) && this.endUser != this.accId) {
            this.showClearCart = true;
            return;
        }
    }
    @track selectedDivisionCode = '-';
    handleDivisionCodeChange(event) {
        debugger;
        this.selectedDivisionCode = event.target.value;
        this.showselectedDivisionCode = this.selectedDivisionCode;
        this.divisioncodes = this.divisioncodes.map(item => {
            return {
                ...item,
                selected: item.value === this.selectedDivisionCode
            };
        });
        // if (this.selectedDivisionCode == '07' || this.selectedDivisionCode == '08') {
        //     this.userEstimate = '';
        //     this.is07Or08Code = true;
        //     this.show0522MOdal = false;

        // }
        // else {
            this.is07Or08Code = false;
            this.showIntimateSales = false;
            this.showIntimateToOWner = false;
            this.show0708AddressModal = false;
            this.userEstimate = '';
            this.selectedProjectId = this.notAvailableProj[0].value;
            this.getAddressForDiCodes();
        // }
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
    handleIntimateSales() {
        this.intimateOwner();
    }
    handleReEnterEstimate() {
        this.is07Or08Code = false;
        this.showIntimateToOWner = false;
        this.showProvisionCodesModal = true;
        this.getAddressForDiCodes();
    }
    ValidateUserEstimate() {
        debugger;
        this.isLoading = true;
        checkEstimateValidation({ estimate: this.userEstimate, accId: this.loggedAccount.Id })
            .then(result => {
                if (result == 'valid') {
                    // this.showProvisionCodesModal=false;
                    this.showIntimateToOWner = false;
                    this.is07Or08Code = false;
                    this.show0708AddressModal=true;
                    this.intimateOwner();
                }
                if (result == 'invalid') {
                    // this.showProvisionCodesModal=false;
                    this.is07Or08Code = true;
                    this.showIntimateToOWner = true;
                }
                this.isLoading = false;
            }).catch(error => {
                this.isLoading = false;
                console.log('Error while validating estimate ---> ' + JSON.stringify(error));
            })
    }
    intimateOwner() {
        debugger;
        this.isLoading = true;
        
        ValidateEstimate({ estimate: this.userEstimate, accId: this.loggedAccount.Id })
            .then(result => {
                if (result.isPresent == 'success') {
                    this.estimateLineItems = result.estimateLineItemList;
                    this.showIntimateToOWner = false;
                    // this.is07Or08Code=false;
                    // this.showProvisionCodesModal=false;                
                    // this.handle0708AddressNext();
                    // this.userEstimate='';
                    let allRawAddresses = [];
                    let allFormattedAddresses = [];
                    let index = 0;
                    for (let source in result.addressessMap) {
                        if(source == 'Estimate Shipping') {
                            this.orderShipAddress = result.addressessMap[source][0];
                        }
                        if(source == 'Estimate Billing') {
                            this.billAddrs = result.addressessMap[source][0];
                        }
                        if(source == 'Estimate Shipping') {
                        // if(source != 'Account Billing' || source != 'Estimate Shipping' || source != 'Estimate Billing') {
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
                                    this.selected0708address = {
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
                    this.addressesOf0708 = allRawAddresses;
                    this.formattedAddressesOf0708 = allFormattedAddresses.filter(
                        (obj, index, self) => index === self.findIndex(o => o.address === obj.address)
                    );

                    console.log('Raw Addresses => ', JSON.stringify(this.addressesOf0708));
                    console.log('Formatted Addresses => ', JSON.stringify(this.formattedAddressesOf0708));
                    console.log('Selected Address => ', JSON.stringify(this.selected0708address));

                    this.estimateListPriceList = result.estimateListPriceList;

                }
                else if (result.isPresent == 'fail') {
                    // this.showProvisionCodesModal=false;                
                    this.showIntimateToOWner = false;
                    this.is07Or08Code = false;
                    this.showIntimateSales = true;
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.log('Error while validating estimate ---> ' + JSON.stringify(error));
                this.isLoading = false;
            })
    }
    handle0708AddrSelect(event) {
        debugger;
        const selectedAddrId = event.target.dataset.id;
        this.formattedAddressesOf0708 = this.formattedAddressesOf0708.map(addr => ({
            ...addr,
            selected: addr.id == selectedAddrId
        }));
        this.selected0708address = this.addressesOf0708.find(addr => addr.id == selectedAddrId);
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
        this.divisioncodes = this.divisioncodes.map(item => {
            return {
                ...item,
                selected: false
            };
        });
    }
    handle0708AddressNext() {
        debugger
        this.show0708AddressModal = false;
        // this.orderShipAddress = this.selected0708address;
        this.handleAddToCart();
    }
    handle0708addressBack() {
        this.show0708AddressModal = false;
        this.is07Or08Code = true;
        this.showProvisionCodesModal = true;
        // this.userEstimate='';

    }
    @track showProjectError = false;
    async handleAddressNext() {
        debugger;
        // if(this.selectedProjectId == null || this.selectedProjectId == '') {
        //     this.showProjectError = true;
        //     return;
        // }
        const selectedCode = this.showselectedDivisionCode;
        
        if(!this.hasProductFamily && (this.filteredFamily=='none'|| this.filteredFamily=='' || this.filteredFamily=='-')){
            this.showSelectFamily = true;
            return;
        }
        await this.getOnLoadData();
        this.showselectedDivisionCode = selectedCode;
        this.show0522MOdal = false;
        this.orderShipAddress = this.selectedAddr;
        this.showProvisionCodesModal = false;
        this.hasProductFamily = true;
        // this.handleAddToCart();

    }
    handleaddressBack() {
        this.show0522MOdal = false;
        this.showProvisionCodesModal = true;
    }
    handleEstiamteChange(event) {
        debugger
        this.userEstimate = event.target.value;
        if (this.userEstimate.length > 0) {
            this.requireEstimateMsg = false;
        }
        else {
            this.requireEstimateMsg = true;
        }
        console.log('userEstimate: ' + this.userEstimate)

    }
    handleSelectAll(event) {
        const currChoice = event.target.checked;
        const displayIds = new Set(this.productsToDisplay.map(p => p.Id));
        this.allProducts.forEach(product => {
            if (displayIds.has(product.Id)) {
                product.selected = currChoice;
            }
        });
        this.productsToDisplay.forEach(product => {
            product.selected = currChoice;
        });
    }

    handleSelect(event) {
        debugger;
        const currChoice = event.target.checked;
        const selectedPdtId = event.target.dataset.id;
        this.allProducts.forEach(product => {
            if (product.Id == selectedPdtId) {
                product.selected = currChoice;
            }
        });
        this.productsToDisplay.forEach(product => {
            if (product.Id == selectedPdtId) {
                product.selected = currChoice;
            }
        });
    }

    handleQuantityChange(event) {
        const quantity = event.target.value;
        const selectedPdtId = event.target.dataset.id;
        this.allProducts.forEach((product) => {
            if (product.Id == selectedPdtId) {
                product.quantity = quantity;
            }
        });
        this.productsToDisplay.forEach((product) => {
            if (product.Id == selectedPdtId) {
                product.quantity = quantity;
            }
        })
    }
    handleInitaiteBackModal() {
        this.showIntimateSales = false;
        this.is07Or08Code = false;
        this.showProvisionCodesModal = true;
    }
    handleCloseModal() {
        this.showSuccessModal = false;
        this.showErrorModal = false;
        this.showProvisionCodesModal = false;
        this.showIntimateSales = false;
        this.userEstimate = '';
        this.show05NotExistance=false;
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

    hideSidePanel2(event) {
        debugger;
        this.addNewAddrComp = false;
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
    hideSidePanelOfProduct(event){
        this.showSidePanel = event.detail;
    }
    getStockBadgeClass(product) {
        return 'badge bg-' + product.stockClass;
    }

    // handleChange(event) {
    //     debugger;
    //     const selectedChange = event.target.id;
    //     const selectedValue = event.target.value;
    //     if (selectedChange.includes('view')) {
    //         this.tileView = selectedValue == 'tile' ? true : false;
    //         this.listView = selectedValue == 'list' ? true : false;
    //     }
    //     else if (selectedChange.includes('sort')) {
    //         if (selectedValue == 'ascending') {
    //             this.productsToDisplay = this.productsToDisplay.sort((a, b) => {
    //                 return a.sortPrice - b.sortPrice;
    //             });
    //         } else if (selectedValue == 'descending') {
    //             this.productsToDisplay = this.productsToDisplay.sort((a, b) => {
    //                 return b.sortPrice - a.sortPrice;
    //             });
    //         }
    //     }
    //     else if (selectedChange.includes('family')) {
    //         this.filteredFamily = selectedValue;
    //         this.getOnLoadData().then(() => {
    //             if (selectedValue !== 'all') {
    //                 this.productsToDisplay = this.allProducts.filter(p => p.Family === selectedValue);
    //             } else {
    //                 this.productsToDisplay = this.allProducts;
    //             }
    //         }).catch(error => {
    //             console.error('Error loading data:', error);
    //         });
    //     }
    // }


    handleChange(event) {
    debugger;
    const selectedChange = event.target.id;
    const selectedValue = event.target.value;

    // view
    if (selectedChange.includes('view')) {

        //mob
        if (this.isMobile) {
            if (selectedValue === 'list') {
                this.listView = true;
                this.tileView = false;
            } else {
                this.tileView = true;
                this.listView = false;
            }
        }
        
        else {
            this.tileView = selectedValue === 'tile';
            this.listView = selectedValue === 'list';
        }
    }

    // sort
    else if (selectedChange.includes('sort')) {
        if (selectedValue === 'ascending') {
            this.productsToDisplay = [...this.productsToDisplay].sort(
                (a, b) => a.sortPrice - b.sortPrice
            );
        } else if (selectedValue === 'descending') {
            this.productsToDisplay = [...this.productsToDisplay].sort(
                (a, b) => b.sortPrice - a.sortPrice
            );
        }
    }

    // fam
    else if (selectedChange.includes('family')) {
        this.filteredFamily = selectedValue;
        const selectedDivCode = this.showselectedDivisionCode;
        this.getOnLoadData().then(() => {
            if (selectedValue !== 'all') {
                this.productsToDisplay = this.allProducts.filter(
                    p => p.Family === selectedValue
                );
            } else {
                this.productsToDisplay = this.allProducts;
            }
            this.showselectedDivisionCode = selectedDivCode;
        }).catch(error => {
            console.error('Error loading data:', error);
        });
    }
}

// async handleChange(event) {
//     debugger;
//     const selectedChange = event.target.id;
//     const selectedValue = event.target.value;

//     if (selectedChange.includes('view')) {
//         this.tileView = selectedValue === 'tile';
//         this.listView = selectedValue === 'list';
//     } 
//     else if (selectedChange.includes('sort')) {
//         if (selectedValue === 'ascending') {
//             this.productsToDisplay = [...this.productsToDisplay].sort((a, b) => a.sortPrice - b.sortPrice);
//         } else if (selectedValue === 'descending') {
//             this.productsToDisplay = [...this.productsToDisplay].sort((a, b) => b.sortPrice - a.sortPrice);
//         }
//     } 
//     else if (selectedChange.includes('family')) {
//         this.filteredFamily = selectedValue;
//         try {
            
//             if(!this.hasProductFamily && (this.filteredFamily=='none'|| this.filteredFamily=='' || this.filteredFamily=='-')){
//                 this.showSelectFamily = true;                
//                 return;
//             }
//             this.showSelectFamily = false;
//             // await this.getOnLoadData(); // Wait for async data to finish loading
//             if (selectedValue !== '-') {
//                 this.productsToDisplay = this.allProducts.filter(p => p.Family === selectedValue);
//             } else {
//                 this.productsToDisplay = this.allProducts;
//             }
//         } catch (error) {
//             console.error('Error loading data:', error);
//         }
//     }
// }


    clearCart() {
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
                    this.handleAddToCart1();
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
    handleSearchProject(event) {
        this.searchProjectKey = event.target.value.toLowerCase();
        this.filteredOptions = this.projectOptions.filter(opt =>
            opt.label.toLowerCase().includes(this.searchProjectKey)
        );
    }

    handleSelectProject(event) {
        debugger
        const selected = event.target.textContent;
        const selectedId = event.target.dataset.value;
        this.searchProjectKey = selected;
        this.selectedProjectId = selectedId;
        this.showProjectError = false;
        this.filteredOptions = [];
    }
    get hasCodeAndFamily(){
        return this.hasProductFamily && (this.showselectedDivisionCode !=null && this.showselectedDivisionCode !='-' && this.showselectedDivisionCode !='');
    }
    handleFillValues(){
        debugger;
        this.divisioncodes = this.divisioncodes.map(item => {
            return {
                ...item,
                selected: false
            };
        });
        this.showProvisionCodesModal = true;
    }
}