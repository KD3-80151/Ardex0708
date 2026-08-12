import { LightningElement,track,api,wire } from 'lwc';
import getSideBarOnLoadData from '@salesforce/apex/InitiateReturn_Controller.getSideBarOnLoadData';
import pdtImg from '@salesforce/label/c.Universal_Product_Image';
import getEstimateLineItems from '@salesforce/apex/CreatePOFromQuoteController.getEstimateLineItems';
import createPO from '@salesforce/apex/CreatePOFromQuoteController.createPO';
import {CloseActionScreenEvent} from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createUploadSession from '@salesforce/apex/folderFileManagerController.createUploadSession';
import uploadChunk from '@salesforce/apex/folderFileManagerController.uploadChunk';
import createSubDocumentWithPublicLink from '@salesforce/apex/folderFileManagerController.createSubDocumentWithPublicLink';
import updateQuote from '@salesforce/apex/CreatePOFromQuoteController.updateQuote';
import { CurrentPageReference } from 'lightning/navigation';



export default class CreatePOFromQuote extends LightningElement {
    @track quoteId;
    @track estimateLineItems=[];
    @track finalEstimateLineItems=[];
    @track noELIs=false;
    @track productXimageUrl;
    @track isLoading=false;
    @track PONamesList=[];
    @track itemsTodisplay=[];
    @track curPageNum;
    @track pageSize=4;
    @api _recordId;
    @api _child="false";
    @track quoteRec;
    @track hasGSTDoc = true;
    @track hasPartenerDoc = true;
    @track showUploadDocScreen = false;
    @track gstFile;
    @track gstFileName;
    @track deedFile;
    @track deedFileName;
    @track documentsList = [];
    CHUNK_SIZE = 2 * 1024 * 1024;
    @track pendingPos = [];
    @api get child(){
        return this._child;
    }
    set child(value){
        this._child="true";
        
    }
    @api get recordId(){
        return this.quoteId;
    }
    set recordId(value){
        this.quoteId = value;
        if(this.quoteId){
            this.tryLoadEstimateItems();
        }
    }
    get isUploadDisabled(){
        if(!this.hasGSTDoc && !this.gstFile) return true;
        else if(!this.hasPartenerDoc && !this.deedFile) return true;
        else return false;
    }
    tryLoadEstimateItems() {
        if (this.quoteId && this.productXimageUrl) {
            this.getProductImages();
        }
    }
    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }
 
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;
 
        if (recordId && recordId !== this.recordId) {
            this.recordId = recordId;
        }
    }
 
    @wire(getSideBarOnLoadData)
        wiredSidebarItems(result) {
            debugger;
            this.isLoading = true;
            if (result.data) {
                this.productXimageUrl = result.data.productXimageUrl;            
                this.isLoading = false;
                this.tryLoadEstimateItems();
            } else if (result.error) {
                console.error('Error fetching sidebar sections:', result.error);
                this.isLoading = false;
            }
        }
    getProductImages(){
        debugger;
        getEstimateLineItems({ quoteId: this.quoteId })
        .then(result => {
            console.log('result', result);
            if(result){
                debugger;
                if(result.estimateLineItems==undefined || result.estimateLineItems.length<=0 || result.estimateLineItems ==null){
                    this.isLoading=true;
                    this.noELIs=true;
                    this.showUploadDocScreen = false;
                }else{
                    this.noELIs=false;
                    this.isLoading=false;
                    this.quoteRec = result?.rec;
                    if(this.quoteRec){
                        this.hasGSTDoc = this.quoteRec?.GST_Certificate__c;
                        this.hasPartenerDoc =this.quoteRec?.Partnership_document__c;
                        if(!this.hasGSTDoc || !this.hasPartenerDoc){
                            this.showUploadDocScreen = true;
                        }
                    }
                    this.estimateLineItems = result.estimateLineItems.map((item,index)=>{
                        return {
                            ...item,
                            index:index+1,
                            imageUrl: (this.productXimageUrl[item.Product2Id]?.[0]) ? this.productXimageUrl[item.Product2Id]?.[0] : '/sfc/servlet.shepherd/version/download/' + pdtImg,
                            POPrice:0,
                            itemPOQty:0,
                            checked:false,
                            price: Number(item.TotalPrice).toLocaleString('en-IN', {
                                style: 'currency',
                                currency: 'INR',
                                maximumFractionDigits: 2
                            })

                        }
                    });
                    this.finalEstimateLineItems =this.estimateLineItems.filter(item=>item.checked);
                    setTimeout(() => {
                        const pagination = this.template.querySelector('c-custom-pagination-comp');
                        if (pagination) pagination.setPagination(this.pageSize);
                    });
                }
                if(result.PONamesList!=null && result.PONamesList.length>0 && result.PONamesList!=undefined){
                    this.PONamesList=result.PONamesList;
                    this.showUploadDocScreen = false;
                }
                if(result.documentsList!=null && result.documentsList.length>0 && result.documentsList!=undefined){
                    this.documentsList = result.documentsList;
                    
                }
                if(result.pendingPos !=null && result.pendingPos.length>0){
                    this.pendingPos =result.pendingPos;
                }

                this.isLoading=false;
            }
        })
        .catch(error => {
            console.log('error', error);
        })
    }
    handleQuantityChange(event){
        debugger
        const id=event.target.dataset.id;
        this.estimateLineItems.forEach((item,index)=>{
            if(item.Id==id){
                let value=Number(event.target.value);
                if (value < 0 || isNaN(value)) {
                value = 0;
                event.target.value = 0; 
            }
                item.itemPOQty=value;
                item.POPrice=((item.TotalPrice)/(item.Quantity))*(item.itemPOQty);
                item.POPrice= Number(item.POPrice).toLocaleString('en-IN', {
                    style: 'currency',
                    currency: 'INR',
                    maximumFractionDigits: 2
                })
            }
        })
        this.finalEstimateLineItems  = this.estimateLineItems.filter(item => item.checked);
        this.refreshItemsToDisplay();
    }
    handleClose() {
        debugger;
        let event = new CustomEvent('cancelclick', { detail: { close: true } });
        this.dispatchEvent(event);
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction();
    }
    closeQuickAction() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
    handleDateChange(event){
        debugger;
        this.date=event.target.value;
    }
    handlePONumberChange(event){
        debugger;
        this.PONumber=event.target.value;
    }
    showToastEvent(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }
    handleCreatePO(){
        debugger;

        if(this.date==null ||this.date==''|| this.date==undefined||this.PONumber==null||this.PONumber==''||this.PONumber==undefined ){
            this.showToastEvent('Error', 'Please enter PO Number and Date to Proceed', 'error');
            return;
        }
        if(this.PONamesList.length>0 && this.PONamesList.includes(this.PONumber)){
            this.showToastEvent('Error', 'PO Number already Exists with the same name,Please enter another PO Number', 'error');          
            return;
        }
        if(this.finalEstimateLineItems.length<=0){
            this.showToastEvent('Error', 'Please select atleast one Product to create PO', 'error');
            return ;
        }
        if (this.finalEstimateLineItems.some(item => item.itemPOQty <= 0)) {
            this.showToastEvent('Error','Please enter the quantity for all Selected Products with minimum value 1','error');
            return;
        }
            
        createPO({quoteId:this.quoteId,PODate:this.date,PONumber:this.PONumber,estimateLineItems:this.finalEstimateLineItems})
        .then(result=>{
                const evt = new ShowToastEvent({
                    title: 'Success',
                    message: 'PO Created Successfully',
                    variant: 'success'
                });
                this.dispatchEvent(evt);
                let event = new CustomEvent('createpo', { detail: { POName: this.PONumber } });
                this.dispatchEvent(event);
        })
        .catch(error=>{
            const evt = new ShowToastEvent({
                    title: 'Error',
                    message: error.body.message,
                    variant: 'error'
                });
                this.dispatchEvent(evt);
        })
        .finally(() => {
            debugger
            if(this._child!="true"){
                this.handleClose();
            }
        });
    }
    handleCheckAll(event){
        debugger;
        const isChecked = event.target.checked;
        this.estimateLineItems = this.estimateLineItems.map(item => {
            return { ...item, checked: isChecked };          
        });
        this.finalEstimateLineItems  = this.estimateLineItems.filter(item => item.checked);
        this.refreshItemsToDisplay();
    }
    handleCheckboxChange(event) {
        debugger
        const id = event.target.dataset.id;
        const isChecked = event.target.checked;

        this.estimateLineItems = this.estimateLineItems.map(item => {
            if (item.Id === id) {
                return { ...item, checked: isChecked };
            }
            return {...item}; 
        });
        this.finalEstimateLineItems  = this.estimateLineItems.filter(item => item.checked);
        this.refreshItemsToDisplay();
    }
    jobPaginationCallback(event){
        debugger
        this.itemsTodisplay = event.detail.recordToDisplay || [];
        this.curPageNum = event.detail.curPage || 1;
        this.refreshItemsToDisplay();
    }
    refreshItemsToDisplay() {
        debugger;
        const page = this.curPageNum || 1;
        this.itemsTodisplay = [...this.estimateLineItems.slice((page - 1) * this.pageSize, page * this.pageSize)];
    }
    handleFileSelection(event) {
        debugger;
        const file = event.target.files?.[0];
        console.log('Selected file: ', event.target.files[0]);
        console.log('File name: ', event.target.files[0].name);
        console.log('Size:', event.target.files[0].size);
        console.log('Type:', event.target.files[0].type);

        if (!file) return;
        const docType = event.target.dataset.id;
        if(docType=='GST'){
            this.gstFile = file;
            this.gstFileName = file.name;
        }
        if(docType=='DEED'){
            this.deedFile = file;
            this.deedFileName = file.name;
        }       
    }
    readAsBase64(blob) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => resolve(reader.result.split(',')[1]);
            reader.onerror = reject;
            reader.readAsDataURL(blob);
        });
    }

    async uploadInChunks(uploadUrl, file) {
       try{
         debugger;
        const size = file.size;

        let start = 0;
        let end = Math.min(this.CHUNK_SIZE, size);
        let lastResponse = null;

        while (start < size) {
            const chunk = file.slice(start, end);
            const base64Chunk = await this.readAsBase64(chunk);

            lastResponse = await uploadChunk({
                uploadUrl,
                base64Chunk,
                startByte: start,
                endByte: end,
                totalSize: size
            });

            start = end;
            end = Math.min(end + this.CHUNK_SIZE, size);
        }

        const json = JSON.parse(lastResponse);
        return json.id;
       }catch(e){
            console.log('error', e);
            this.showToastEvent('Error', 'Failed to Upload files');
            return;
       }
    }
    async handleSubmit(event){
        debugger;
        if(this.hasGSTDoc==false){
            if(!this.gstFile){
                this.showToastEvent('Error', 'Please Select GST File to Upload ', 'error');
                return;
            }
            const folderId = this.documentsList.find(item=>item.Name =='GST')?.Id;
            await  this.uploadFiles(this.gstFileName,folderId,this.gstFile);
            this.hasGSTDoc = true;
        }
        if(this.hasPartenerDoc==false){
            if(!this.deedFile){
                this.showToastEvent('Error', 'Please Select Partnership Deed File to Upload ', 'error');
                return;
            }
            const folderId = this.documentsList.find(item=>item.Name =='Partnership Deed')?.Id;
            await this.uploadFiles(this.deedFileName,folderId,this.deedFile);
            this.hasPartenerDoc = true;
        }
        if(this.hasPartenerDoc && this.hasGSTDoc){
            this.UpdateQuote();
        }

    }
    async uploadFiles(fileName,folderId,file){
        try{
            const uploadUrl = await createUploadSession({
            fileName: fileName,
            folderId: folderId
            });
            const itemId = await this.uploadInChunks(uploadUrl, file);
            await createSubDocumentWithPublicLink({
                itemId,
                parentDocumentId: folderId,
                fileName: fileName
            });
        }catch(error){
            this.showToastEvent('Error','Failed to Upload files');
            return;
        }
    }
    async UpdateQuote(){
        try{
            debugger;
            this.showToastEvent('Success','Files uploaded Successfully.','success');
            const result = await updateQuote({quoteId: this.quoteId})
            this.tryLoadEstimateItems();
            this.showUploadDocScreen = false;
            this.documentsList = [1];
        }catch(error){
            console.error(error);
        }
    }

}