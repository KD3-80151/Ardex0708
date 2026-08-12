import { LightningElement,track,wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import getVisits from '@salesforce/apex/VisitController.getVisits';



export default class VisitsVST extends NavigationMixin(LightningElement) {
    @track visits=[];
    @track error;

@wire(getVisits)
wiredVisits({ data, error }) {
  if (data) {
    this.visits = data.map((visit, index) => {
      const addr = visit.Visit_Address__c || {};
      const addressParts = [
        addr.street,
        addr.city,
        addr.state,
        addr.postalCode,
        addr.country
      ].filter(part => part && part.trim() !== '');
      
      const combinedAddress = addressParts.join(', ');
      
      return {
        ...visit,
        sNo: index + 1,
        Visit_Description__c: visit.Visit_Description__c!=null?visit.Visit_Description__c:'',
        Visit_Status__c: visit.Visit_Status__c!=null?visit.Visit_Status__c:'',
        nightStayText: visit.Night_Stay__c ? 'Yes' : 'No',
        dateTime: visit.Visit_Date_Time__c!=null ? new Date(visit.Visit_Date_Time__c).toLocaleString():'',
        combinedAddress
      };
    });
    this.error = null;
  } else {
    this.error = error;
    this.visits = null;
  }
}


handleCreateVisit(){
    this[NavigationMixin.Navigate]({
        type:'standard__objectPage',
        attributes:{
           objectApiName: 'Visit__c',
           actionName: 'new'
        }
    })

}
  handleCreateTask(event){
    debugger
    const visitId=event.target.dataset.id;
    this[NavigationMixin.Navigate]({
        type:'standard__objectPage',
        attributes:{
           objectApiName: 'Task',
           actionName: 'new'
        },
        state: {
            defaultFieldValues: encodeDefaultFieldValues({
                WhatId: visitId,
                Subject: 'Follow up Visit',
                Status: 'Not Started'
            })
        }
    })
  }
  handleLogActivity(event){
    debugger
    const visitId=event.target.dataset.id;
    this[NavigationMixin.Navigate]({
        type:'standard__objectPage',
        attributes:{
           objectApiName: 'Task',
           actionName: 'new'
        },
        state: {
            defaultFieldValues: encodeDefaultFieldValues({
                WhatId: visitId,
                Subject: 'Follow up Visit',
                Status: 'Completed'
            })
        }
    })
  }
}