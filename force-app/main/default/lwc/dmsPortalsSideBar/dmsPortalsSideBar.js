import { LightningElement, track, wire } from 'lwc';
import { loadStyle } from 'lightning/platformResourceLoader';
import bootstrapCSS from '@salesforce/resourceUrl/Bootstrap';
import FontAwesome from '@salesforce/resourceUrl/FontAwesome';
import sideBarLogo from '@salesforce/resourceUrl/sideBarLogo';
import sideBarLogoMobile from '@salesforce/resourceUrl/sideBarLogoMobile';
import getSideBarOnLoadData from '@salesforce/apex/DmsPortal_Controller.getSideBarOnLoadData';
import personProfile from '@salesforce/resourceUrl/personProfile';

export default class DmsPortalSideBar extends LightningElement {
    @track personProfile = personProfile;
    @track loggedUser = {};
    @track loggedAccount = {};
    @track loggedContact = {};
    @track userProfile = {};
    @track profilePicId = '';
    @track currencyConversionList = [];
    @track sidebarSectionsWithClasses = [];
    @track allPdts = [];
    @track allOrders = [];
    @track productXimageUrl;
    @track productXpricebookentry;
    @track activeLink = 'dashboard';
    @track sidebarVisible = false;
    @track isContracted = false;
    @track isLoading = false;
    @track searchTerm = '';
    sideBarLogo = sideBarLogo;
    sideBarLogoMobile = sideBarLogoMobile;
    @track showDashboardScreen = true;

    connectedCallback() {
        debugger;
        loadStyle(this, FontAwesome + '/FontAwesome/css/all.min.css')
        .then(() => console.log('Icons loaded'))
        .catch(error => console.error('Error loading styles', error));
        loadStyle(this, bootstrapCSS + '/bootstrap-5.3.5-dist/css/bootstrap.min.css')
        .then(() => console.log('Bootstrap CSS loaded'))
        .catch((error) => console.error('Error loading Bootstrap CSS:', error));
        this.loadData();
        const url = window.location.href;
        const urlParams = new URLSearchParams(url.split('?')[1]);
        if (urlParams.has('accId')) {
            this.accId = urlParams.get('accId');
            this.activeLink = 'oemInventory';
        }
        if (urlParams.has('leadId')) {
            this.leadId = urlParams.get('leadId');
            this.activeLink = 'oemInventory';
        }
    }

    loadData() {
        debugger;
        this.isLoading = true;
        getSideBarOnLoadData()
        .then(result => {
            if (result) {
                this.sidebarItems = result.sidebarSections;
                this.productXimageUrl = result.productXimageUrl;
                this.allPdts = result.allPdts;
                this.allOrders = result.orders;
                this.productXpricebookentry = result.productXpricebookentry;
                this.invoicesList = result.invoicesList;
                this.sidebarSectionsWithClasses = this.sidebarItems.map((section) => {
                    return {
                        ...section,
                        items: section.items.map((item) => ({
                            ...item,
                            class: this.getItemClass(item.value),
                            // iconClass: this.getIconClass(item)
                        }))
                    };
                });
                this.loggedUser = result.loggedInUser;
                this.loggedAccount = result.loggedInAccount;
                this.loggedContact = result.loggedInContact;
                this.currencyConversionList = result.currencyConversionList;
                this.userProfile = {
                    firstName: this.loggedContact.FirstName || '',
                    lastName: this.loggedContact.LastName || '',
                    email: this.loggedContact.Email || '',
                    username: this.loggedUser.Username || '',
                    userImageUrl: this.loggedContact.Profile_Pic_Attachment_Id__c ? '/sfc/servlet.shepherd/version/download/' + this.loggedContact.Profile_Pic_Attachment_Id__c : this.personProfile
                };
                this.profilePicId = this.loggedContact.Profile_Pic_Attachment_Id__c;
                this.isLoading = false;
            } else {
                console.error('Error fetching sidebar sections.');
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.error('Error fetching sidebar sections:', error);
            this.isLoading = false;
        });
    }

    getItemClass(value) {
        return value === this.activeLink ? 'gap-2 sidebar-content active' : 'gap-2 sidebar-content';
    }

    // getIconClass(item) {
    //     return item.value === this.activeLink ?
    //     item.activeIcon :
    //     item.inactiveIcon;
    // }

    toggleSidebar() {
        debugger;
        this.sidebarVisible = !this.sidebarVisible;
    }

    toggleContraction() {
        debugger;
        this.isContracted = !this.isContracted;
    }

    setActive(event) {
        debugger
        this.showDashboardScreen = true;
        this.searchTerm='';
        if(event.currentTarget.getAttribute('data-value')) {
            var value = event.currentTarget.getAttribute('data-value');
            this.activeLink = value;
        } else if(event.detail.component){
            var value = event.detail.component;
            this.activeLink = value;
        }
        if (!value) {
            console.warn('data-value is missing on clicked element');
            return;
        }
        // Recompute the item classes to reflect the new active state
        this.sidebarSectionsWithClasses = this.sidebarSectionsWithClasses.map((section) => {
            return {
                ...section,
                items: section.items.map((item) => ({
                    ...item,
                    class: this.getItemClass(item.value),
                    // iconClass: this.getIconClass(item)
                }))
            };
        });
    }

    handleSearch(event) {
        debugger;
        this.searchTerm = event.detail.value;
        this.showDashboardScreen = false;

    }
    get showDashboard() {
        return this.searchTerm.length <= 0 && this.showDashboardScreen ;
    }
    handleSearchCompClose(event){
        debugger;
        this.showDashboardScreen = true;
        
    }

    // handleOpenComponent(event) {
    //     const value = event.detail.component;
    //     this.activeLink = value;
    //     if (!value) {
    //         console.warn('data-value is missing on clicked element');
    //         return;
    //     }
    //     this.sidebarSectionsWithClasses = this.sidebarSectionsWithClasses.map((section) => {
    //         return {
    //             ...section,
    //             items: section.items.map((item) => ({
    //                 ...item,
    //                 class: this.getItemClass(item.value)
    //             }))
    //         };
    //     });
    // }

    get sidebarClass() {
        let classes = 'sidebar-container';
        if (this.sidebarVisible) classes += ' visible';
        if (this.isContracted) classes += ' contracted';
        return classes;
    }

    get isDashboard() {
        return this.activeLink == 'dashboard';
    }
    get isOrder() {
        return this.activeLink == 'orders';
    }

    // get isLeads(){
    //     return this.activeLink == 'leads';
    // }

    // get isVisits(){
    //     return this.activeLink == 'visits';
    // }

    get isOem() {
        return this.activeLink == 'oemInventory';
    }
    get isLead(){
        return this.activeLink == 'allLeads';
    }
    get isAccount(){
        return this.activeLink == 'allAccounts';
    }
    get isDealer() {
        return this.activeLink == 'dealerInventory';
    }
    get isCart() {
        return this.activeLink == 'shoppingCart';
    }
    get isCreditLine(){
        return this.activeLink == 'creditLine';
    }
    get isPaymentHistory() {
        return this.activeLink == 'paymentHistory';
    }
    get isReturnItem() {
        return this.activeLink == 'return';
    }
    get isAlert() {
        return this.activeLink == 'alerts';
    }
    get isScheme() {
        return this.activeLink == 'schemes';
    }
    get isTicket() {
        return this.activeLink == 'tickets';
    }
    get isFeedBack() {
        return this.activeLink == 'feedback';
    }
    get isBlog() {
        return this.activeLink == 'blogs';
    }
    get isAddress() {
        return this.activeLink == 'address';
    }
    get isDocs() {
        return this.activeLink == 'docs';
    }
    get isProfile() {
        return this.activeLink == 'profile';
    }
    get isOrderForProject(){
        debugger
        return this.activeLink == 'orderforproject';
    }
}