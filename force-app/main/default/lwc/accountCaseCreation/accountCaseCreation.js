import { LightningElement,wire,api } from 'lwc';
import getAccountAddresses from '@salesforce/apex/CaseAssignmentHelper.getAccountAddresses';
import getStateCodeMap from '@salesforce/apex/CaseAssignmentHelper.getStateCodeMap';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';




export default class AccountCaseCreation extends NavigationMixin(LightningElement) {
    @api recordId;
    addresses=[];
    error=null;
    selectedAddress=null;
    showCaseRecordForm=false;
    stateCodeMap;
    columns=[
        {label:'Address',fieldName:'Address'},      
    ];
    
    @wire(getAccountAddresses,{accountId:'$recordId'})
    wiredCallback(result){
        debugger;
        const {data,error}=result;
        if(data){
          this.addresses=data.map((record,index)=>{
            return {
                Id:index,
                Address:record
            }
          } );
          console.log('this.addresses==>'+this.addresses);
          this.error=null;
        }else if(error){
           this.error=error;
           this.addresses=null;
        }
    }
@wire(getStateCodeMap)
wiredStateCodes({ data, error }) {
    if (data) {
        debugger;
        this.stateCodeMap = data;
    } else if (error) {
        console.error('Error fetching state codes', error);
    }
}

    handleChange(event){
        debugger;
        this.selectedAddress=event.target.value.split(',');
        this.showCaseRecordForm=true;
        
    }
    handleNext(){
        debugger;       
        if(this.showCaseRecordForm){
              const defaultValues = encodeDefaultFieldValues({
            'AccountId': this.recordId,          
            'Address__Street__s': this.selectedAddress[0],
            'Address__City__s':  this.selectedAddress[1],
            'Address__StateCode__s': this.stateCodeMap[this.selectedAddress[2]],
            'Address__PostalCode__s': this.selectedAddress[3],
            'Address__Country__s':  this.selectedAddress[4]
        });
                  this[NavigationMixin.Navigate]({
                         type: 'standard__objectPage',
                         attributes: {
                         objectApiName: 'Case',
                         actionName: 'new' },
                         state: {
                         defaultFieldValues: 
                       defaultValues,
                   
                        }});
          }
          else{
                this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: 'Select an Address to continue',
                variant: 'error',
                
            })
        );
          }             
    }
   
    
}