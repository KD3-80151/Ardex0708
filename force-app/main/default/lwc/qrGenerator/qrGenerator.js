import { LightningElement } from 'lwc';

export default class QrGenerator extends LightningElement {
//      validateField(event) {
//         const field = event.target;
//         const group = field.closest('.form-group');
//         const errorDiv = group.querySelector('.error');

//          if (!field.required && !field.value) {
//         group.classList.remove('invalid');
//         group.classList.remove('valid');
//         if (errorDiv) errorDiv.style.display = 'none';
//         return;
//     }

//     if (!field.checkValidity()) {
//         group.classList.add('invalid');
//         group.classList.remove('valid');
//         if (errorDiv) errorDiv.style.display = 'block';
//     } else {
//         group.classList.remove('invalid');
//         group.classList.add('valid');
//         if (errorDiv) errorDiv.style.display = 'none';
//     }
// }

//     handleSubmit(event) {
//         event.preventDefault();

//         let isValid = true;
//         const fields = this.template.querySelectorAll('input[required], textarea[required], select[required]');
        
//         fields.forEach(field => {
//             const group = field.closest('.form-group');
//             const errorDiv = group.querySelector('.error');
//             if (!field.checkValidity()) {
//                 group.classList.add('invalid');
//                 group.classList.remove('valid');
//                 if (errorDiv) errorDiv.style.display = 'block';
//                 isValid = false;
//             } else {
//                 group.classList.remove('invalid');
//                 group.classList.add('valid');
//                 if (errorDiv) errorDiv.style.display = 'none';
//             }
//         });

//         if (isValid) {
           
//             console.log('Form is valid. Ready to submit.');
//         }
//     }
}