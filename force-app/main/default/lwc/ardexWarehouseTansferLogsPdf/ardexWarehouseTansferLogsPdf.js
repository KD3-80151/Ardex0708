import { LightningElement,api,wire } from 'lwc';
import {NavigationMixin,CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import generatePdfAndSave from '@salesforce/apex/ardexWarehouseTransferLogsPdf.generatePdfAndSave';
import { CloseActionScreenEvent } from 'lightning/actions';


export default class ArdexWarehouseTansferLogsPdf extends NavigationMixin(LightningElement) {
    recordId;
    URL;
    @wire(CurrentPageReference)
    getStateParameters(pageRef){
       this.recordId=pageRef.state?.recordId || pageRef.state?.c__recordId;
       if(this.recordId){
           this.URL='https://power-speed-75952--dev--c.sandbox.vf.force.com/apex/ArdexWarehouseTransferLogsPdf?id='+this.recordId
       }
       else{
        console.log('No record id found');
       }
    }
    handleSave(){
       generatePdfAndSave({recordId:this.recordId})
       .then(result=>{
           this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'PDF saved as File successfully',
                        variant: 'success'
                    })
                );
                this.dispatchEvent(new CloseActionScreenEvent());
       })
       .catch(error=>{
           this.dispatchEvent(
            new ShowToastEvent({
                title:'Error',
                message:'Error while saving the PDF',
                variant:'error'
            })
           )
       })
    }
    handleCancel(){
        this.dispatchEvent(new CloseActionScreenEvent());
    }
}