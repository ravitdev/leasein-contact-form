(() => {
    document.querySelectorAll('form.leasein-contact').forEach((form, index) => {
        const fields = [...form.querySelectorAll('[data-limit]')];
        const message = form.elements.mensaje;
        const counter = form.querySelector('.counter');
        const hint = form.querySelector('.hint');
        const result = form.querySelector('.result');
        const button = form.querySelector('button');
        const prefix = 'leasein-' + index;
        let timer;
        let pending = false;
        let submitted = false;

        message.id = prefix + '-mensaje';
        form.querySelector('.message-title label').htmlFor = message.id;
        counter.id = prefix + '-count';
        hint.id = prefix + '-hint';

        function updateCount() {
            counter.textContent = Array.from(message.value.trim()).length + ' / ' + message.dataset.limit;
        }

        function hideHint() {
            clearTimeout(timer);
            hint.classList.remove('visible');
        }

        message.addEventListener('input', () => {
            updateCount();
            hideHint();
            if (message.value) {
                hint.classList.add('visible');
                timer = setTimeout(hideHint, 3500);
            }
        });
        message.addEventListener('blur', hideHint);

        function setError(field, text) {
            field.closest('.field').querySelector('.error').textContent = text;
            field.setAttribute('aria-invalid', String(Boolean(text)));
        }

        function validate(field) {
            const value = field.value.trim();
            let error = '';
            if (!value) {
                error = 'Completa este campo.';
            } else if (Array.from(value).length > Number(field.dataset.limit)) {
                error = 'Usa hasta ' + field.dataset.limit + ' caracteres.';
            } else if (field.type === 'email' && (field.validity.typeMismatch ||
                !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value) || /^\.|\.@|\.\./.test(value))) {
                error = 'Introduce un correo electrónico válido.';
            }
            setError(field, error);
        }

        fields.forEach(field => {
            const error = field.closest('.field').querySelector('.error');
            error.id = prefix + '-' + field.name + '-error';
            error.setAttribute('aria-live', 'polite');
            const descriptions = [error.id];
            if (field === message) descriptions.push(counter.id, hint.id);
            field.setAttribute('aria-describedby', descriptions.join(' '));
            field.addEventListener('input', () => {
                result.textContent = '';
                if (submitted) validate(field);
            });
        });

        function feedback(text, error = true) {
            result.classList.toggle('error', error);
            result.textContent = text;
        }

        function focusInvalid() {
            const first = fields.find(field => field.getAttribute('aria-invalid') === 'true');
            first?.focus();
            return Boolean(first);
        }

        function setPending(value) {
            pending = value;
            button.disabled = value;
            button.querySelector('span').textContent = value ? 'Enviando…' : 'Enviar';
            fields.forEach(field => { field.readOnly = value; });
        }

        form.addEventListener('submit', async event => {
            event.preventDefault();
            if (pending) return;
            submitted = true;
            result.textContent = '';
            fields.forEach(validate);
            if (focusInvalid()) return;

            hideHint();
            const data = Object.fromEntries(new FormData(form));
            fields.forEach(field => { data[field.name] = field.value.trim(); });
            setPending(true);
            const controller = new AbortController();
            const timeout = setTimeout(() => controller.abort(), 15000);
            try {
                const response = await fetch(form.action, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify(data),
                    signal: controller.signal
                });
                const body = await response.json();
                if (response.status === 201 && body.ok === true) {
                    form.reset();
                    submitted = false;
                    updateCount();
                    feedback('Gracias por contactarnos', false);
                } else if (response.status === 422) {
                    fields.forEach(field => setError(field, body.errors[field.name] || ''));
                    feedback(body.message);
                } else {
                    feedback('No se pudo guardar tu mensaje. Inténtalo más tarde.');
                }
            } catch {
                feedback('No pudimos confirmar el envío. Revisa tu conexión e inténtalo de nuevo.');
            } finally {
                clearTimeout(timeout);
                setPending(false);
                focusInvalid();
            }
        });
        updateCount();
        setPending(false);
    });
})();
