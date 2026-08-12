import { LightningElement,track,wire } from "lwc";
import { NavigationMixin } from 'lightning/navigation';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import LEAD_OBJECT from '@salesforce/schema/Lead';

export default class LeadNewButtonOverride extends NavigationMixin(LightningElement) {


    connectedCallback() {
        debugger;
       this.handleNavigateToNewLead();
    }


     handleNavigateToNewLead() {
        debugger;
        this[NavigationMixin.Navigate]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: 'Lead',
                actionName: 'new'
            },
            state: {
                recordTypeId: '012fs0000000Q0vAAE' 
            }
        });
    }


    
}