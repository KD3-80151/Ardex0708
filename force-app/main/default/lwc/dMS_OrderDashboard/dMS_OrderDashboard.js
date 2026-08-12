import { LightningElement, track } from 'lwc';

export default class DMS_OrderDashboard extends LightningElement {
    @track showSidePanel = true;
    closeSidePanel(){
        this.showSidePanel = false;
    }
}