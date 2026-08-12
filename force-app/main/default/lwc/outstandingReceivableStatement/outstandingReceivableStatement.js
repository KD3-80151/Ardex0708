import { LightningElement, track } from 'lwc';
import canAccess from '@salesforce/apex/ReportVisibilityService.canAccess';

const SECTIONS = [
    {
        title: 'Product Wise Margins',
        items: [
            {
                id: 'margins',
                label: 'Product wise Margins',
                icon: 'utility:product_item',
                description: 'Product-wise net sales & margins'
            },
            {
                id: 'marginsgross',
                label: 'Product-wise Margin Report with Net Invoice Value',
                icon: 'utility:product_item',
                description: 'Same as above · invoiced value incl. GST'
            },
            {
                id: 'pgmonthly',
                label: 'Product Group wise Sales',
                icon: 'utility:chart',
                description: 'Monthly net sales by product group'
            }
        ]
    },
    {
        title: 'Outstanding Receivable Amount',
        items: [
            {
                id: 'customer',
                label: 'Customer wise Receivable Amount',
                icon: 'utility:groups',
                description: 'Outstanding receivables aged by customer'
            },
            {
                id: 'debtors',
                label: 'Invoice wise Debtors Ageing',
                icon: 'utility:file',
                description: 'Open invoice detail aged by due month'
            },
            {
                id: 'credit',
                label: 'Customer Credit Review',
                icon: 'utility:advanced_function',
                description: 'Debtors ageing with credit profile'
            }
        ]
    },
    {
        title: 'Sales and Order Status',
        items: [
            {
                id: 'salesperson',
                label: 'Salesperson Sales vs Target',
                icon: 'utility:target',
                description: 'Sales achievement vs monthly targets'
            },
            {
                id: 'regionoffice',
                label: 'Region and Office wise Sales',
                icon: 'utility:world',
                description: 'Order value & net sales by region / office'
            },
            {
                id: 'custsales',
                label: 'Customer wise Order & Net Sales',
                icon: 'utility:people',
                description: 'Order value & net sales by customer'
            }
        ]
    },
    {
        title: 'Dealer Report',
        items: [
            {
                id: 'dealerbilling',
                label: 'New Dealer (05+08) Billed',
                icon: 'utility:company',
                description: 'Dealer monthly billing · divisions 05 + 08'
            }
        ]
    },
    {
        title: 'Sales Person with Target Vs Achievement',
        items: [
            {
                id: 'pgtarget',
                label: 'Sales Person with Target Vs Achievement',
                icon: 'utility:metrics',
                description: 'Salesperson × division target vs actuals'
            }
        ]
    },
    {
        title: 'Monthly Sales Report',
        items: [
            {
                id: 'custmonthly',
                label: 'Customer wise Sales',
                icon: 'utility:chart',
                description: 'Monthly net sales with YoY growth'
            }
        ]
    },
    {
        title: 'Employee Performance',
        items: [
            {
                id: 'empperf',
                label: 'Employee Performance',
                icon: 'utility:user',
                description: '05 & 08 monthly actuals vs budget'
            }
        ]
    }
];

export default class OutstandingReceivableStatement extends LightningElement {
    @track activeView = 'margins';
    @track accessChecked = false;
    @track hasAccess = false;

    connectedCallback() {
        canAccess()
            .then((ok) => { this.hasAccess = ok === true; this.accessChecked = true; })
            .catch(() => { this.hasAccess = false; this.accessChecked = true; });
    }

    get showNoAccess() { return this.accessChecked && !this.hasAccess; }
    get showApp() { return this.accessChecked && this.hasAccess; }

    get navSections() {
        return SECTIONS.map((sec) => ({
            title: sec.title,
            items: sec.items.map((it) => ({
                ...it,
                cls: it.id === this.activeView ? 'ors-nav-item ors-nav-active' : 'ors-nav-item'
            }))
        }));
    }

    get activeLabel() {
        for (const sec of SECTIONS) {
            const found = sec.items.find((it) => it.id === this.activeView);
            if (found) { return found.label; }
        }
        return '';
    }

    get showMargins() { return this.activeView === 'margins'; }
    get showMarginsGross() { return this.activeView === 'marginsgross'; }
    get showCustomer() { return this.activeView === 'customer'; }
    get showSalesperson() { return this.activeView === 'salesperson'; }
    get showDebtors() { return this.activeView === 'debtors'; }
    get showCredit() { return this.activeView === 'credit'; }
    get showRegionOffice() { return this.activeView === 'regionoffice'; }
    get showCustSales() { return this.activeView === 'custsales'; }
    get showDealerBilling() { return this.activeView === 'dealerbilling'; }
    get showPgTarget() { return this.activeView === 'pgtarget'; }
    get showCustMonthly() { return this.activeView === 'custmonthly'; }
    get showEmpPerf() { return this.activeView === 'empperf'; }
    get showPgMonthly() { return this.activeView === 'pgmonthly'; }

    handleNav(event) {
        this.activeView = event.currentTarget.dataset.id;
    }
}