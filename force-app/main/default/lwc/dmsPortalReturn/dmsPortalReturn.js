import { LightningElement, wire, track, api } from 'lwc';
import getReturnItem from '@salesforce/apex/DmsPortal_Controller.getReturnItem';
import pdtImg from '@salesforce/label/c.Universal_Product_Image'

export default class DmsPortalReturn extends LightningElement {
    @api get productXimageUrl() {
        return this._productXimageUrl;
    }
    set productXimageUrl(value) {
        this._productXimageUrl = value;
        if(value) {
            this.getOnLoadData();
        }
    }
    @api get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value) {
        this._loggedAccount = value;
        if(value) {
            this.getOnLoadData();
        }
    }
    @api loggedUser;
    @track isLoading = false;
    @track showSidePanel = false;
    @track returnList=[];
    @track returnStatus = [];
    @track returnDetails = {};

    get hasReturns() {
        return this.returnList && this.returnList.length > 0;
    }
    getOnLoadData() {
        this.isLoading = true;
        if(this.loggedAccount && this.productXimageUrl){
            getReturnItem({accId : this.loggedAccount.Id})
            .then(result => {
                debugger;
                this.returnStatus = Object.keys(result.returnStatus).map(key => ({
                                        label: result.returnStatus[key]
                                    }));
                this.returnList = result.returns.map(item=> { 
                    const returnItem = {...item};
                    returnItem.Return_Line_Items__r = item.Return_Line_Items__r ? item.Return_Line_Items__r.map(rli => {
                        return {
                            ...rli,
                            imageUrl: (this.productXimageUrl[rli.Order_Product__r.Product2Id]?.[0]) ? this.productXimageUrl[rli.Order_Product__r.Product2Id]?.[0] : '/sfc/servlet.shepherd/version/download/' + pdtImg
                        }
                    }) : [];
                    returnItem.formattedDate = item.CreatedDate ? new Date(item.CreatedDate).toLocaleDateString('en-GB', {day: '2-digit',month: 'short',year: 'numeric'}) : 'Not Mentioned';
                    returnItem.badgeClass = item.Approval_Status__c ? this.getBageClass(item.Approval_Status__c) : '';
                    return returnItem;
                });
                this.isLoading = false;
            })
            .catch(error => {
                console.log('Error on loading returns ---> ' + JSON.stringify(error));
                this.returnList = [];
                this.isLoading = false;
            })
        }
    }

    viewDetails(event){
        debugger;
        const returnId = event.target.dataset.id;
        this.returnDetails = this.returnList.find(retrn => retrn.Id === returnId);
        this.showSidePanel = true;
    }

    hideSidePanel(event){
        debugger;
        this.showSidePanel = event.detail;
    }

    closeSidePanel(){
        this.showSidePanel = false;
    }

    getBageClass(status){
        if(status=='Approved'){
            return 'badgeClass Approved';
        }
        else if(status=='Pending'){
            return ' badgeClass Pending';  
        }
        else if(status=='Sent'){
            return 'badgeClass Sent';  
        }
        else if(status=='Rejected'){
            return 'badgeClass Rejected';  
        }
    }
}