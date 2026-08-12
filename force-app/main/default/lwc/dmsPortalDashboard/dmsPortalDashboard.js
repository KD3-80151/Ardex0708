import { LightningElement, track, api } from 'lwc';
import { loadStyle } from 'lightning/platformResourceLoader';
import bootstrapCSS from '@salesforce/resourceUrl/Bootstrap';
import poppinsFont from '@salesforce/resourceUrl/poppinsFont';

export default class DmsPortalDashboard extends LightningElement {
    @track activeTab = 'order';
    @track showAddressSidePanel = false;
    @api loggedAccount;
    @api loggedUser;
    @api invoicesList;
    @api orders;
    @track showContactSidePanel = false;
    // connectedCallback() {
    //     // loadStyle(this, `${poppinsFont}/poppins.css`);
    //     loadStyle(this, bootstrapCSS + '/bootstrap-5.3.5-dist/css/bootstrap.min.css')
    //     .then(() => {
    //         console.log('Bootstrap CSS loaded');
    //     })
    //     .catch((error) => {
    //         console.error('Error loading Bootstrap CSS:', error);
    //     });
    // }

    get tabs() {
        return [
            { id: 'order', label: 'Order Insight', class: this.activeTab === 'order' ? 'nav-link active' : 'nav-link' },
            { id: 'product', label: 'Product Performance', class: this.activeTab === 'product' ? 'nav-link active' : 'nav-link' },
            { id: 'payments', label: 'Payments and Financial', class: this.activeTab === 'payments' ? 'nav-link active' : 'nav-link' },
            // { id: 'inventory', label: 'Inventory Management', class: this.activeTab === 'inventory' ? 'nav-link active' : 'nav-link' },
            { id: 'service', label: 'Service and Support', class: this.activeTab === 'service' ? 'nav-link active' : 'nav-link' }
        ];
    }

    handleTabClick(event) {
        this.activeTab = event.target.dataset.id;
    }

    get isOrder() {
        return this.activeTab === 'order';
    }

    get isProduct() {
        return this.activeTab === 'product';
    }

    get isPayments() {
        return this.activeTab === 'payments';
    }

    get isInventory() {
        return this.activeTab === 'inventory';
    }

    get isService() {
        return this.activeTab === 'service';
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
    // chenchulakshmi
    handleNewAddress(){
        this.showAddressSidePanel = true;
    }
     closeSidePanel(){
        debugger;
        this.showAddressSidePanel = false;
    }
    handleCallNow(){
        this.showContactSidePanel=true;
    }
    closeContactSidePanel(){
        debugger;
        this.showContactSidePanel=false;
    }
}