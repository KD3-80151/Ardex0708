import { LightningElement, api, track, wire } from 'lwc';
import sidebarImg from '@salesforce/resourceUrl/sidebarImg';
import { CurrentPageReference } from 'lightning/navigation';

export default class FieldVisitSideBar extends LightningElement {
    sidebarImgUrl = sidebarImg;
    @track isSidebarVisible = true;
    @track dashboard = true;
    @track todaysTask = false;
    @track beatPlanner = false;
    @track schedularInsights = false;
    @track travelInsights = false;
    @track windowWidth = window.innerWidth;
    @track defaultTab;

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        debugger;
        if (currentPageReference) {
            this.defaultTab = currentPageReference.state.c__key || 'dashboard';
            if(this.defaultTab === 'todaysTask'){
                this.dashboard = false;
                this.todaysTask = true;
            }else if(this.defaultTab === 'beatPlanner'){
                this.dashboard = false;
                this.beatPlanner = true;
            }else{
                this.dashboard = true;
            }
        }
    }

    connectedCallback() {
        this.checkWindowWidth();
        window.addEventListener('resize', this.handleResize);
    }

    renderedCallback() {
        if (this.defaultTab) {
            const tabMap = {
                dashboard: 'Dashboard',
                todaysTask: "Today's task",
                beatPlanner: 'Beat Planner',
                schedularInsights: 'Scheduler Insights',
                travelInsights: 'Travel Insights'
            };
            const label = tabMap[this.defaultTab];
            if (label) {
                this.setActiveComponent(this.defaultTab);
                this.updateSidebarActiveClass(label);
            }
            this.defaultTab = null;
        }
    }

    disconnectedCallback() {
        window.removeEventListener('resize', this.handleResize);
    }

    handleResize = () => {
        this.checkWindowWidth();
    };

    checkWindowWidth() {
        if (window.innerWidth <= 1024) {
            this.isSidebarVisible = false;
        } else {
            this.isSidebarVisible = true;
        }
        // console.log('window-width', window.innerWidth);
    }

    // handleClick(event) {
    //     debugger;
    //     const selectedLineItemInnerText = event.target.innerText;
    //     const activeComponent = event.target.innerText;
    //     const sideBarLineItems = this.template.querySelectorAll('.sidebar-line-item');
    //     const mobileSideBarLineItems = this.template.querySelectorAll('.mobile-sidebar-line-item');
    //     if(sideBarLineItems){
    //         sideBarLineItems.forEach((item) => {
    //             item.classList.remove('active');
    //         });
    //         sideBarLineItems.forEach((item) => {
    //             if(item.innerText === selectedLineItemInnerText) {
    //                 item.classList.add('active');
    //             }
    //         });
    //     }
    //     if(mobileSideBarLineItems){
    //         mobileSideBarLineItems.forEach((item) => {
    //             item.classList.remove('active');
    //         });
    //         mobileSideBarLineItems.forEach((item) => {
    //             if(item.innerText === selectedLineItemInnerText) {
    //                 item.classList.add('active');
    //             }
    //         });
    //     }
    //     switch(activeComponent) {
    //         case 'Today\'s task':
    //             this.dashboard = false;
    //             this.todaysTask = true;
    //             this.beatPlanner = false;
    //             this.schedularInsights = false;
    //             this.travelInsights = false;
    //             break;
    //         case 'Beat Planner':
    //             this.dashboard = false;
    //             this.todaysTask = false;
    //             this.beatPlanner = true;
    //             this.schedularInsights = false;
    //             this.travelInsights = false;
    //             break;
    //         case 'Scheduler Insights':
    //             this.dashboard = false;
    //             this.todaysTask = false;
    //             this.beatPlanner = false;
    //             this.schedularInsights = true;
    //             this.travelInsights = false;
    //             break;
    //         case 'Travel Insights':
    //             this.dashboard = false;
    //             this.todaysTask = false;
    //             this.beatPlanner = false;
    //             this.schedularInsights = false;
    //             this.travelInsights = true;
    //             break;
    //         default:
    //             this.dashboard = true;
    //             this.todaysTask = false;
    //             this.beatPlanner = false;
    //             this.schedularInsights = false;
    //             this.travelInsights = false;
    //             break;
    //     }
    // }

    setActiveComponent(componentName) {
        this.dashboard = componentName === 'dashboard';
        this.todaysTask = componentName === 'todaysTask';
        this.beatPlanner = componentName === 'beatPlanner';
        this.schedularInsights = componentName === 'schedularInsights';
        this.travelInsights = componentName === 'travelInsights';
    }

    updateSidebarActiveClass(label) {
        const sideBarLineItems = this.template.querySelectorAll('.sidebar-line-item');
        const mobileSideBarLineItems = this.template.querySelectorAll('.mobile-sidebar-line-item');
        [...sideBarLineItems, ...mobileSideBarLineItems].forEach((item) => {
            item.classList.toggle('active', item.innerText.trim() === label);
        });
    }

    handleClick(event) {
        const selectedText = event.target.innerText.trim();
        let tab = 'dashboard';
        switch (selectedText) {
            case "Today's task":
                tab = 'todaysTask';
                break;
            case 'Beat Planner':
                tab = 'beatPlanner';
                break;
            case 'Scheduler Insights':
                tab = 'schedularInsights';
                break;
            case 'Travel Insights':
                tab = 'travelInsights';
                break;
        }
        this.setActiveComponent(tab);
        this.updateSidebarActiveClass(selectedText);
    }
}